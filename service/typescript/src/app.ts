/**
 * HydraX DevOps Engineer take-home v1 — TypeScript service.
 *
 * Express + pg. Four endpoints:
 *   - GET  /healthz       — liveness; does NOT check the DB.
 *   - GET  /readyz        — readiness; pings DB; returns 200 / 503.
 *   - GET  /v1/messages   — last 10 rows from `messages` ordered by created_at DESC.
 *   - POST /v1/messages   — insert a bounded-length message; returns 201.
 *
 * Logging: structured JSON via stdout. Every request gets request_id + route +
 * status + duration_ms. If the inbound request has an X-Request-Id header, it's
 * honoured; otherwise we generate one.
 */
import { randomUUID } from "node:crypto";
import express, {
  type NextFunction,
  type Request,
  type Response,
} from "express";
import pg from "pg";

const BUILD_SHA = process.env.BUILD_SHA ?? "unknown";

// DATABASE_URL is set explicitly in docker-compose.yml for local dev and
// composed from DATABASE_{HOST,PORT,NAME,USER,PASSWORD} env vars in the ECS
// task definition. Fall back to a local default so `npm run dev` works for a
// quick smoke test without docker-compose.
const DATABASE_URL =
  process.env.DATABASE_URL ??
  "postgresql://appuser:hunter2-dev@localhost:5432/messages";

function resolveDatabaseUrl(): string {
  if (process.env.DATABASE_HOST) {
    const host = process.env.DATABASE_HOST;
    const port = process.env.DATABASE_PORT ?? "5432";
    const name = process.env.DATABASE_NAME ?? "messages";
    const user = process.env.DATABASE_USER ?? "appuser";
    const pw = process.env.DATABASE_PASSWORD ?? "";
    return `postgresql://${user}:${pw}@${host}:${port}/${name}`;
  }
  return DATABASE_URL;
}

function logJson(entry: Record<string, unknown>): void {
  console.log(JSON.stringify({ ts: Date.now(), ...entry }));
}

export function createApp(pool?: pg.Pool): express.Express {
  const dbPool =
    pool ??
    new pg.Pool({ connectionString: resolveDatabaseUrl(), max: 4, min: 1 });
  const app = express();
  app.use(express.json({ limit: "16kb" }));

  // request_id + structured-access-log middleware
  app.use((req: Request, res: Response, next: NextFunction) => {
    const requestId =
      (req.header("x-request-id") as string | undefined) ?? randomUUID();
    res.setHeader("x-request-id", requestId);
    const start = process.hrtime.bigint();
    res.on("finish", () => {
      const durationMs = Number(process.hrtime.bigint() - start) / 1_000_000;
      logJson({
        level: "INFO",
        request_id: requestId,
        route: `${req.method} ${req.path}`,
        status: res.statusCode,
        duration_ms: Number(durationMs.toFixed(2)),
      });
    });
    next();
  });

  app.get("/healthz", (_req: Request, res: Response) => {
    res.status(200).json({ status: "ok", build_sha: BUILD_SHA });
  });

  app.get("/readyz", async (_req: Request, res: Response) => {
    try {
      await dbPool.query("SELECT 1");
      res.status(200).json({ status: "ready" });
    } catch (err) {
      res
        .status(503)
        .json({ status: "not_ready", reason: (err as Error).name });
    }
  });

  app.get("/v1/messages", async (_req: Request, res: Response) => {
    const { rows } = await dbPool.query(
      "SELECT id, body, created_at FROM messages ORDER BY created_at DESC LIMIT 10",
    );
    res.status(200).json({ messages: rows });
  });

  app.post("/v1/messages", async (req: Request, res: Response) => {
    const body = req.body?.body;
    if (typeof body !== "string" || body.length === 0 || body.length > 1000) {
      res
        .status(400)
        .json({ error: "body must be a string of 1..1000 characters" });
      return;
    }
    const { rows } = await dbPool.query(
      "INSERT INTO messages (body) VALUES ($1) RETURNING id, body, created_at",
      [body],
    );
    res.status(201).json(rows[0]);
  });

  return app;
}
