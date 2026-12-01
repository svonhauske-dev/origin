-- Disk IO maintenance — run once, then the two cron jobs keep it from recurring.
-- Context: Supabase "Disk IO Budget depleting" warning, Sept 24 2026.
--
-- Findings (measured, not assumed):
--   cron.job_run_details   277 MB / 208,414 rows / 437 MB WAL written / never purged
--   net._http_response     173 MB physical (22,141 pages) holding 372 live rows
--   all 13 app tables       ~3 MB combined
--   shared_buffers         224 MB (Micro compute) — a 471 MB DB cannot stay cached
--
-- Why they grow:
--   pg_cron logs every run (cron.log_run=on, cron.log_statement=on) so each of the
--   1,488 daily http_post runs writes a ~1.3 kB row containing the full SQL command.
--   Nothing ever deleted from that table, so autovacuum never ran on it either.
--   pg_net's worker expires responses on a 6h TTL (pg_net.ttl), but its deletes are
--   HOT-pruned rather than vacuumed, so the free space never reaches the FSM and
--   every insert extends the file — ~1.2 MB/day, unbounded.
--
-- Privileges: postgres has DELETE + TRUNCATE on both tables (verified) but owns
-- neither (supabase_admin does), so VACUUM FULL / ALTER TABLE are not available.
-- TRUNCATE is therefore the only way to hand the physical space back.

-- 1. Reclaim ~450 MB. Both tables are extension logs; no Origin code reads either.
truncate cron.job_run_details;
truncate net._http_response;

-- 2. Keep pg_cron history bounded at 3 days. DELETE (not TRUNCATE) so the history
--    stays usable for debugging; the dead tuples now make autovacuum kick in, which
--    keeps the physical size flat.
select cron.schedule(
  'purge-cron-run-details',
  '7 4 * * *',
  $$delete from cron.job_run_details where end_time < now() - interval '3 days'$$
);

-- 3. Keep pg_net's response log from re-extending. TRUNCATE weekly because DELETE
--    would leave the same unreclaimable pages. Safe: every net.http_post in this
--    project is fire-and-forget — no caller reads net._http_response.
select cron.schedule(
  'purge-net-http-response',
  '15 4 * * 0',
  $$truncate net._http_response$$
);

-- Verify after running:
--   select pg_size_pretty(pg_database_size('postgres'));                  -- expect ~20 MB
--   select jobid, jobname, schedule, active from cron.job order by jobid;  -- expect 4 jobs
