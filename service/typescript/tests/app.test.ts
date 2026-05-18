/**
 * HydraX DevOps Engineer take-home v1 — TypeScript tests.
 */
import { describe, expect, it, vi } from "vitest";
import request from "supertest";
import { createApp } from "../src/app.js";

function makeMockPool(queryImpl?: (sql: string) => Promise<{ rows: unknown[] }>) {
  return {
    query: queryImpl
      ? vi.fn(queryImpl)
      : vi.fn(async () => ({ rows: [{ "?column?": 1 }] })),
  } as unknown as import("pg").Pool;
}

describe("healthz", () => {
  it("returns 200 with status ok and build_sha", async () => {
    const app = createApp(makeMockPool());
    const resp = await request(app).get("/healthz");
    expect(resp.status).toBe(200);
    expect(resp.body.status).toBe("ok");
    expect(resp.body.build_sha).toBeDefined();
  });

  it("echoes the inbound x-request-id header", async () => {
    const app = createApp(makeMockPool());
    const resp = await request(app)
      .get("/healthz")
      .set("x-request-id", "test-req-456");
    expect(resp.headers["x-request-id"]).toBe("test-req-456");
  });

  it("generates an x-request-id when none is provided", async () => {
    const app = createApp(makeMockPool());
    const resp = await request(app).get("/healthz");
    expect(resp.headers["x-request-id"]).toBeDefined();
    expect((resp.headers["x-request-id"] as string).length).toBeGreaterThan(0);
  });
});

describe("readyz", () => {
  it("returns 503 when the DB is unreachable", async () => {
    const failingPool = makeMockPool(async () => {
      throw new Error("connection refused");
    });
    const app = createApp(failingPool);
    const resp = await request(app).get("/readyz");
    expect(resp.status).toBe(503);
    expect(resp.body.status).toBe("not_ready");
  });
});

describe("POST /v1/messages", () => {
  it("rejects empty body", async () => {
    const app = createApp(makeMockPool());
    const resp = await request(app).post("/v1/messages").send({ body: "" });
    expect(resp.status).toBe(400);
  });

  it("rejects oversize body", async () => {
    const app = createApp(makeMockPool());
    const resp = await request(app)
      .post("/v1/messages")
      .send({ body: "x".repeat(1001) });
    expect(resp.status).toBe(400);
  });
});
