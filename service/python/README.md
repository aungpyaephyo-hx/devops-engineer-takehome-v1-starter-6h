# `service/python/`

Python flavour of the take-home service. Stack: FastAPI + psycopg (binary + pool).

If you're using the TypeScript flavour, **delete this folder entirely** and change `docker-compose.yml`'s `service: build: context:` to `./service/typescript`.

## What's wired

- `app.py` — 4 endpoints (`/healthz`, `/readyz`, `GET/POST /v1/messages`), JSON-formatted access logs, `x-request-id` middleware, psycopg connection pool opened/closed via FastAPI lifespan.
- `migrations/0001_init.sql` — `messages` table + `created_at DESC` index.
- `tests/test_app.py` — 7 unit tests using `TestClient` with a mocked pool (no live Postgres needed for the test suite).
- `Dockerfile` — multi-stage build, slim base, dedicated `app` user/group at UID 10001, `HEALTHCHECK`, `EXPOSE 8080`.
- `requirements.txt` / `requirements-dev.txt` — pinned versions.

## Local dev

```bash
# from this folder
python -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt

# unit tests (no Postgres needed)
pytest -v

# run the service against the docker-compose Postgres
DATABASE_URL=postgresql://dev:dev@localhost:5432/messages PORT=8080 python app.py
```

Or via docker-compose from the project root (`make up` + `make migrate`).

## Reading order

`app.py` is the entire service. Read it top to bottom. Pay attention to:

1. How `DATABASE_URL` is resolved (`os.environ.get(...)` with a fallback).
2. How `request_id` is generated and propagated.
3. How the connection pool's lifecycle is bound to the FastAPI app's lifespan.
4. How the runtime container actually runs (cross-reference with `Dockerfile`).
