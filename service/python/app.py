"""
HydraX DevOps Engineer take-home v1 — Python service.

FastAPI + psycopg. Four endpoints:
  - GET  /healthz       — liveness; does NOT check the DB.
  - GET  /readyz        — readiness; pings DB; returns 200 / 503.
  - GET  /v1/messages   — last 10 rows from `messages` ordered by created_at DESC.
  - POST /v1/messages   — insert a bounded-length message; returns 201.

Logging: structured JSON via stdout. Every request gets request_id + route +
status + duration_ms. If the inbound request has an X-Request-Id header, it's
honoured; otherwise we generate one.

Config: every secret comes from the environment. The ECS task definition
populates DATABASE_PASSWORD from Secrets Manager at task launch; docker-compose
populates DATABASE_URL directly for local dev.
"""
from __future__ import annotations

import json
import logging
import os
import time
import uuid
from contextlib import asynccontextmanager
from typing import Any

import psycopg
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, Field

BUILD_SHA = os.environ.get("BUILD_SHA", "unknown")
LOG_LEVEL = os.environ.get("LOG_LEVEL", "info").upper()
PORT = int(os.environ.get("PORT", "8080"))

# DATABASE_URL is set explicitly in docker-compose.yml for local dev and
# composed from DATABASE_{HOST,PORT,NAME,USER,PASSWORD} env vars in the ECS
# task definition. Fall back to a local default so `python app.py` works for
# a quick smoke test without docker-compose.
DATABASE_URL = os.environ.get(
    "DATABASE_URL",
    "postgresql://appuser:hunter2-dev@localhost:5432/messages",
)


def _compose_database_url() -> str:
    """If DATABASE_URL not set but the parts are, build it from parts."""
    host = os.environ.get("DATABASE_HOST")
    if not host:
        return DATABASE_URL
    port = os.environ.get("DATABASE_PORT", "5432")
    name = os.environ.get("DATABASE_NAME", "messages")
    user = os.environ.get("DATABASE_USER", "appuser")
    pw = os.environ.get("DATABASE_PASSWORD", "")
    return f"postgresql://{user}:{pw}@{host}:{port}/{name}"


RESOLVED_DATABASE_URL = _compose_database_url() if os.environ.get("DATABASE_HOST") else DATABASE_URL


# ---------------- Logging (structured JSON to stdout) ----------------

class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, Any] = {
            "ts": int(time.time() * 1000),
            "level": record.levelname,
            "msg": record.getMessage(),
            "logger": record.name,
        }
        if hasattr(record, "request_id"):
            payload["request_id"] = record.request_id
        if hasattr(record, "route"):
            payload["route"] = record.route
        if hasattr(record, "status"):
            payload["status"] = record.status
        if hasattr(record, "duration_ms"):
            payload["duration_ms"] = record.duration_ms
        if record.exc_info:
            payload["exc"] = self.formatException(record.exc_info)
        return json.dumps(payload)


_handler = logging.StreamHandler()
_handler.setFormatter(JsonFormatter())
logging.basicConfig(level=LOG_LEVEL, handlers=[_handler])
log = logging.getLogger("messages-service")


# ---------------- Lifespan: open / close DB pool ----------------

@asynccontextmanager
async def lifespan(app: FastAPI):
    """Open the DB pool at startup, close at shutdown."""
    pool = ConnectionPool(RESOLVED_DATABASE_URL, min_size=1, max_size=4, open=True)
    app.state.pool = pool
    log.info(f"DB pool opened (min=1, max=4, build_sha={BUILD_SHA})")
    try:
        yield
    finally:
        pool.close()
        log.info("DB pool closed")


app = FastAPI(title="messages-service", lifespan=lifespan)


# ---------------- Request-ID + structured-access-log middleware ----------------

@app.middleware("http")
async def access_log_middleware(request: Request, call_next):
    request_id = request.headers.get("x-request-id") or str(uuid.uuid4())
    request.state.request_id = request_id
    start = time.perf_counter()
    response = await call_next(request)
    duration_ms = round((time.perf_counter() - start) * 1000, 2)
    response.headers["x-request-id"] = request_id
    log.info(
        f"{request.method} {request.url.path} -> {response.status_code}",
        extra={
            "request_id": request_id,
            "route": f"{request.method} {request.url.path}",
            "status": response.status_code,
            "duration_ms": duration_ms,
        },
    )
    return response


# ---------------- Models ----------------

class MessageCreate(BaseModel):
    body: str = Field(..., min_length=1, max_length=1000)


class Message(BaseModel):
    id: int
    body: str
    created_at: str


# ---------------- Endpoints ----------------

@app.get("/healthz")
def healthz() -> JSONResponse:
    """Liveness — does NOT check DB. Always 200 unless the process is dead."""
    return JSONResponse(
        status_code=200,
        content={"status": "ok", "build_sha": BUILD_SHA},
    )


@app.get("/readyz")
def readyz(request: Request) -> JSONResponse:
    """Readiness — pings DB. Returns 200 when DB reachable, 503 otherwise."""
    try:
        with request.app.state.pool.connection() as conn:
            conn.execute("SELECT 1")
        return JSONResponse(status_code=200, content={"status": "ready"})
    except psycopg.Error as exc:
        return JSONResponse(
            status_code=503,
            content={"status": "not_ready", "reason": exc.__class__.__name__},
        )


@app.get("/v1/messages")
def list_messages(request: Request) -> dict[str, list[dict[str, Any]]]:
    """Return last 10 messages, newest first."""
    with request.app.state.pool.connection() as conn:
        rows = conn.execute(
            "SELECT id, body, created_at FROM messages ORDER BY created_at DESC LIMIT 10"
        ).fetchall()
    return {
        "messages": [
            {"id": r[0], "body": r[1], "created_at": r[2].isoformat()}
            for r in rows
        ]
    }


@app.post("/v1/messages", status_code=201)
def create_message(payload: MessageCreate, request: Request) -> dict[str, Any]:
    """Insert a message. Body length is enforced by the Pydantic model + DB CHECK."""
    try:
        with request.app.state.pool.connection() as conn:
            row = conn.execute(
                "INSERT INTO messages (body) VALUES (%s) RETURNING id, body, created_at",
                (payload.body,),
            ).fetchone()
            conn.commit()
    except psycopg.errors.CheckViolation as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    return {"id": row[0], "body": row[1], "created_at": row[2].isoformat()}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=PORT)
