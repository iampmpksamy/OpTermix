-- For scripts/m13/er-check.py: every table of the seven schemas, and every pair of them joined by a foreign key.
WITH t AS (SELECT c.oid, n.nspname || '.' || c.relname AS name FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname IN ('identity','infrastructure','synchronization','activity','orchestration','knowledge','platform') AND c.relkind IN ('r','p') AND NOT c.relispartition)
SELECT 'table|' || name FROM t
UNION SELECT DISTINCT 'key|' || a.name || '|' || b.name FROM pg_constraint k JOIN t a ON a.oid = k.conrelid JOIN t b ON b.oid = k.confrelid WHERE k.contype = 'f';
