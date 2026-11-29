-- Draft: generic records preserve the client's existing SQLite representation.
-- Deletions remain as tombstones so offline devices cannot resurrect records.
create table public.task_records (
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('project', 'task')),
  id text not null,
  payload jsonb not null default '{}'::jsonb,
  deleted boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind, id)
);
alter table public.task_records enable row level security;
grant select, insert, update, delete on public.task_records to authenticated;
create policy task_records_owner on public.task_records to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
