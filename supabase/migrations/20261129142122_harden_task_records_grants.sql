-- Deployed 2026-11-29: default TRUNCATE grants bypass row-level security.
-- Restrict client roles to the owner-scoped operations used by the app.
revoke all on table public.task_records from public, anon, authenticated;
grant select, insert, update, delete on table public.task_records to authenticated;
