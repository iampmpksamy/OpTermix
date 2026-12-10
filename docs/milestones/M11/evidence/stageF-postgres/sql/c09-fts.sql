-- Check 9: full-text search: generated tsvector columns with GIN indexes, as optermix_app in org A.
\pset footer off
\c - optermix_app
BEGIN; SELECT proto.ctx('0a000000-0000-7000-8000-00000000000a', '00000000-0000-7000-8000-0000000a0001') IS NOT NULL AS ctx;
EXPLAIN (COSTS OFF) SELECT count(*) FROM activity.activity_events WHERE search_tsv @@ websearch_to_tsquery('simple', 'docker restart healthcheck');
SELECT 'events matching "docker restart healthcheck": ' || count(*) FROM activity.activity_events WHERE search_tsv @@ websearch_to_tsquery('simple', 'docker restart healthcheck');
SELECT 'events matching "nginx -docker": ' || count(*) FROM activity.activity_events WHERE search_tsv @@ websearch_to_tsquery('simple', 'nginx -docker');
SELECT 'top 3 ranked chunks for "restart loop": ' || string_agg(left(content, 40), ' | ') FROM (SELECT content FROM knowledge.knowledge_chunks WHERE search_tsv @@ plainto_tsquery('simple', 'restart loop') ORDER BY ts_rank(search_tsv, plainto_tsquery('simple', 'restart loop')) DESC, id LIMIT 3) s;
EXPLAIN (COSTS OFF) SELECT id FROM knowledge.knowledge_chunks WHERE search_tsv @@ plainto_tsquery('simple', 'raid');
SELECT 'chunks matching "raid" (org A only): ' || count(*) FROM knowledge.knowledge_chunks WHERE search_tsv @@ plainto_tsquery('simple', 'raid');
COMMIT;
\c - postgres
SELECT 'superuser reference, org A "docker restart healthcheck": ' || count(*) FROM activity.activity_events WHERE organization_id = '0a000000-0000-7000-8000-00000000000a' AND search_tsv @@ websearch_to_tsquery('simple', 'docker restart healthcheck');
SELECT 'superuser reference, all orgs: ' || count(*) FROM activity.activity_events WHERE search_tsv @@ websearch_to_tsquery('simple', 'docker restart healthcheck');
SELECT 'superuser reference, chunks "raid" org A / all: ' || count(*) FILTER (WHERE organization_id = '0a000000-0000-7000-8000-00000000000a') || ' / ' || count(*) FROM knowledge.knowledge_chunks WHERE search_tsv @@ plainto_tsquery('simple', 'raid');
