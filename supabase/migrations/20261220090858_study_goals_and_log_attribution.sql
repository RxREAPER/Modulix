-- Extend task_records to sync temporary study goals alongside projects and tasks,
-- and add task_id + goal_id columns to public.time_logs for end-to-end attribution.
alter table public.task_records
  drop constraint if exists task_records_kind_check;

alter table public.task_records
  add constraint task_records_kind_check
  check (kind in ('project', 'task', 'goal'));

alter table public.time_logs
  add column if not exists task_id text,
  add column if not exists goal_id text;

create index if not exists idx_time_logs_user_task_timestamp
  on public.time_logs (user_id, task_id, timestamp desc)
  where task_id is not null;

create index if not exists idx_time_logs_user_goal_timestamp
  on public.time_logs (user_id, goal_id, timestamp desc)
  where goal_id is not null;
