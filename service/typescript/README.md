# `service/typescript/`

TypeScript flavour of the take-home service. Stack: Express + pg.

If you're using the Python flavour, **delete this folder entirely** and ensure `docker-compose.yml`'s `service: build: context:` is `./service/python`.

## What's wired

- `src/app.ts` — 4 endpoints (`/healthz`, `/readyz`, `GET/POST /v1/messages`), JSON-formatted access logs, `x-request-id` middleware, pg connection pool.
- `src/index.ts` — entry point with SIGTERM/SIGINT graceful shutdown.
- `migrations/0001_init.sql` — `messages` table + `created_at DESC` index.
- `tests/app.test.ts` — 7 unit tests using `supertest` with a mocked pool (no live Postgres needed).
- `Dockerfile` — multi-stage build, slim Node 22 base, dedicated `app` user/group at UID 10001, `HEALTHCHECK`.
- `package.json` / `tsconfig.json` — pinned versions.

## Local dev

```bash
# from this folder
npm ci
npm run typecheck
npm test

# run the service against the docker-compose Postgres
DATABASE_URL=postgresql://dev:dev@localhost:5432/messages PORT=8080 npm run dev
```

## Reading order

`src/app.ts` is the entire service. Read it top to bottom. Pay attention to:

1. How `DATABASE_URL` is resolved (`process.env.DATABASE_URL ?? ...` with a fallback).
2. How `x-request-id` is generated and propagated.
3. How the pg `Pool` is constructed and injected (the test suite uses dependency injection).
4. How the runtime container actually runs (cross-reference with `Dockerfile`).
