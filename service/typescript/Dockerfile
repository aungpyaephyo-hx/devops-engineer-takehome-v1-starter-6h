# syntax=docker/dockerfile:1.7
#
# Multi-stage build: build stage installs deps and compiles TS; runtime stage
# copies the compiled JS + node_modules onto a slim Node base. Runs as a
# dedicated non-root user. Final image stays under 200 MB.

# ---------------- Stage 1: build ----------------

FROM node:22-slim AS build

WORKDIR /app

COPY package.json package-lock.json tsconfig.json ./
RUN npm ci

COPY src ./src
RUN npm run build \
    && npm prune --omit=dev


# ---------------- Stage 2: runtime ----------------

FROM node:22-slim AS runtime

ENV NODE_ENV=production

# Dedicated non-root user.
RUN groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --shell /usr/sbin/nologin app

WORKDIR /app

COPY --from=build --chown=app:app /app/dist ./dist
COPY --from=build --chown=app:app /app/node_modules ./node_modules
COPY --from=build --chown=app:app /app/package.json ./package.json

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD node -e "fetch('http://127.0.0.1:8080/healthz').then(r=>r.ok?process.exit(0):process.exit(1)).catch(()=>process.exit(1))" || exit 1

CMD ["node", "dist/index.js"]
