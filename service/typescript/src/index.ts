import { createApp } from "./app.js";

const port = Number(process.env.PORT ?? 8080);
const app = createApp();

const server = app.listen(port, () => {
  console.log(
    JSON.stringify({
      ts: Date.now(),
      level: "INFO",
      event: "server.start",
      port,
    }),
  );
});

const shutdown = (signal: string) => {
  console.log(
    JSON.stringify({
      ts: Date.now(),
      level: "INFO",
      event: "server.shutdown",
      signal,
    }),
  );
  server.close(() => process.exit(0));
};

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));
