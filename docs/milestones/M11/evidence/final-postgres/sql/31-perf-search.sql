-- F2 option (b): reviewed SECURITY DEFINER search functions owned by optermix_search (NOLOGIN, NOBYPASSRLS).
-- RLS stays enabled and forced on the tables. The role's own policy is USING (true): the tenant predicate is
-- written INTO the function, from the same checked context function the policies use (read_org), so a
-- caller without membership or emergency grant gets nothing. Run as `postgres`.
CREATE POLICY search_definer ON activity.activity_events FOR SELECT TO optermix_search USING (true);
CREATE POLICY search_definer ON knowledge.knowledge_chunks FOR SELECT TO optermix_search USING (true);
GRANT SELECT ON activity.activity_events, knowledge.knowledge_chunks TO optermix_search;
CREATE FUNCTION activity.search_events(q text, lim int) RETURNS TABLE (event_id uuid, occurred_at timestamptz, search_text text)
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT e.event_id, e.occurred_at, e.search_text FROM activity.activity_events e
   WHERE e.organization_id = (SELECT optermix.read_org('activity'))
     AND (e.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR e.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[])))
     AND e.search_tsv @@ websearch_to_tsquery('simple', q)
   ORDER BY e.occurred_at DESC LIMIT lim $$;
CREATE FUNCTION activity.count_events(q text) RETURNS bigint
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT count(*) FROM activity.activity_events e
   WHERE e.organization_id = (SELECT optermix.read_org('activity'))
     AND (e.client_id IS NULL OR (SELECT optermix.visible_clients()) IS NULL OR e.client_id = ANY (CAST((SELECT optermix.visible_clients()) AS uuid[])))
     AND e.search_tsv @@ websearch_to_tsquery('simple', q) $$;
CREATE FUNCTION activity.count_payload(doc jsonb) RETURNS bigint
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT count(*) FROM activity.activity_events e
   WHERE e.organization_id = (SELECT optermix.read_org('activity')) AND e.payload @> doc $$;
CREATE FUNCTION knowledge.search_chunks_trgm(q text, lim int) RETURNS TABLE (id uuid, content text)
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = pg_catalog AS $$
  SELECT c.id, c.content FROM knowledge.knowledge_chunks c
   WHERE c.organization_id = (SELECT optermix.read_org('knowledge')) AND c.content ILIKE '%' || q || '%' LIMIT lim $$;
ALTER FUNCTION activity.search_events(text, int) OWNER TO optermix_search;
ALTER FUNCTION activity.count_events(text) OWNER TO optermix_search;
ALTER FUNCTION activity.count_payload(jsonb) OWNER TO optermix_search;
ALTER FUNCTION knowledge.search_chunks_trgm(text, int) OWNER TO optermix_search;
REVOKE EXECUTE ON FUNCTION activity.search_events(text, int), activity.count_events(text), activity.count_payload(jsonb), knowledge.search_chunks_trgm(text, int) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION activity.search_events(text, int), activity.count_events(text), activity.count_payload(jsonb), knowledge.search_chunks_trgm(text, int) TO optermix_app;

-- Measurement helper: EXPLAIN (ANALYZE, BUFFERS) a query `runs` times after one warm-up run; median execution
-- time, rows, buffers, indexes used, rows removed by filters. Runs with the caller's rights and RLS.
CREATE FUNCTION proto.measure(label text, q text, runs int DEFAULT 5) RETURNS text LANGUAGE plpgsql AS $$
DECLARE j jsonb; t numeric[] := '{}'; i int; p jsonb; idx text; nodes text; removed numeric;
BEGIN
  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q INTO j;
  FOR i IN 1..runs LOOP
    EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q INTO j;
    t := t || (j->0->>'Execution Time')::numeric;
  END LOOP;
  p := j->0->'Plan';
  SELECT string_agg(DISTINCT x #>> '{}', ',') INTO idx FROM jsonb_path_query(p, 'strict $.**."Index Name"') x;
  SELECT string_agg(DISTINCT x #>> '{}', ',') INTO nodes FROM jsonb_path_query(p, 'strict $.**."Node Type"') x;
  SELECT sum((x #>> '{}')::numeric) INTO removed FROM jsonb_path_query(p, 'strict $.**."Rows Removed by Filter"') x;
  RETURN format('%s | median %s ms (min %s, max %s, %s runs) | rows %s | shared hit %s read %s | removed by filter %s | indexes %s | nodes %s',
    label, (SELECT round(percentile_cont(0.5) WITHIN GROUP (ORDER BY v)::numeric, 2) FROM unnest(t) v), round((SELECT min(v) FROM unnest(t) v), 2),
    round((SELECT max(v) FROM unnest(t) v), 2), runs, p->>'Actual Rows', p->>'Shared Hit Blocks', p->>'Shared Read Blocks',
    coalesce(removed::text, '0'), coalesce(idx, '-'), nodes);
END $$;
GRANT EXECUTE ON FUNCTION proto.measure(text, text, int) TO optermix_app, optermix_app_rowfn;

-- Vector recall helper: nq random 384-d queries as the CALLER (RLS applies): approximate top-10 (HNSW) against the
-- exact top-10 over the same visible rows (index scans off), plus rows returned, rows of other orgs, mean ms.
CREATE FUNCTION proto.recall(tbl text, filter text, mode text, max_tuples int, nq int,
  OUT queries int, OUT avg_rows numeric, OUT min_rows int, OUT recall_at_10 numeric, OUT foreign_rows int, OUT avg_ms numeric, OUT p95_ms numeric)
  LANGUAGE plpgsql AS $$
DECLARE i int; qv vector(384); hn uuid[]; ex uuid[]; t0 timestamptz; ts numeric[] := '{}'; ov int := 0; rs int := 0; fr int; org uuid := optermix.setting_org();
BEGIN
  PERFORM set_config('hnsw.iterative_scan', mode, true);
  PERFORM set_config('hnsw.max_scan_tuples', max_tuples::text, true);
  queries := nq; min_rows := 10; foreign_rows := 0;
  FOR i IN 1..nq LOOP
    qv := (SELECT array_agg(random() - 0.5)::real[] FROM generate_series(1, 384) WHERE i IS NOT NULL)::vector(384);
    t0 := clock_timestamp();
    EXECUTE format('SELECT array_agg(id) FROM (SELECT id FROM %s WHERE %s ORDER BY embedding::vector(384) <=> $1 LIMIT 10) s', tbl, filter) INTO hn USING qv;
    ts := ts || (extract(epoch FROM clock_timestamp() - t0) * 1000)::numeric;
    EXECUTE format('SELECT count(*) FROM %s WHERE id = ANY ($1) AND organization_id IS DISTINCT FROM $2', tbl) INTO fr USING hn, org;
    foreign_rows := foreign_rows + fr;
    PERFORM set_config('enable_indexscan', 'off', true); PERFORM set_config('enable_bitmapscan', 'off', true);
    EXECUTE format('SELECT array_agg(id) FROM (SELECT id FROM %s WHERE %s ORDER BY embedding::vector(384) <=> $1 LIMIT 10) s', tbl, filter) INTO ex USING qv;
    PERFORM set_config('enable_indexscan', 'on', true); PERFORM set_config('enable_bitmapscan', 'on', true);
    rs := rs + coalesce(array_length(hn, 1), 0); min_rows := least(min_rows, coalesce(array_length(hn, 1), 0));
    ov := ov + (SELECT count(*) FROM unnest(hn) h WHERE h = ANY (ex));
  END LOOP;
  avg_rows := round(rs::numeric / nq, 2); recall_at_10 := round(ov::numeric / (10 * nq), 3);
  avg_ms := round((SELECT avg(v) FROM unnest(ts) v), 2); p95_ms := round((SELECT percentile_cont(0.95) WITHIN GROUP (ORDER BY v) FROM unnest(ts) v)::numeric, 2);
END $$;
GRANT EXECUTE ON FUNCTION proto.recall(text, text, text, int, int) TO optermix_app;
