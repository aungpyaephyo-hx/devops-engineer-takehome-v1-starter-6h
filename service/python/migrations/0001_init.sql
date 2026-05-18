-- 0001_init.sql — initial schema.

CREATE TABLE IF NOT EXISTS messages (
  id         BIGSERIAL PRIMARY KEY,
  body       TEXT NOT NULL CHECK (length(body) <= 1000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS messages_created_at_desc_idx
  ON messages (created_at DESC);
