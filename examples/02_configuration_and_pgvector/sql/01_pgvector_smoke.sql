-- Run with psql -v ON_ERROR_STOP=1 in a dedicated test database.
BEGIN;
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS fk_vector_smoke (
    id integer PRIMARY KEY,
    embedding vector(3) NOT NULL
);

INSERT INTO fk_vector_smoke (id, embedding) VALUES
    (1, '[1,0,0]'),
    (2, '[1,1,0]'),
    (3, '[0,1,0]')
ON CONFLICT (id) DO NOTHING;

CREATE INDEX IF NOT EXISTS fk_vector_smoke_cosine
    ON fk_vector_smoke USING hnsw (embedding vector_cosine_ops);

-- Expected IDs 1, 2, 3 with cosine distances 0, approximately 0.2929, 1.
SELECT id, embedding <=> '[1,0,0]'::vector AS cosine_distance
FROM fk_vector_smoke
ORDER BY embedding <=> '[1,0,0]'::vector
LIMIT 3;
COMMIT;
