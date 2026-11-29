-- Deployed 2026-11-29; existing sessions remain unattributed.
alter table public.time_logs add column if not exists project_id text;
create index if not exists idx_time_logs_user_project_timestamp
  on public.time_logs (user_id, project_id, timestamp desc)
  where project_id is not null;
-- Existing user_id ownership policies continue to protect this column.
