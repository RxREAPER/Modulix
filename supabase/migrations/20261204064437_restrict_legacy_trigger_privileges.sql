-- Application clients do not create database triggers on legacy tables.
revoke trigger on table public.profiles, public.study_editions, public.time_logs,
  public.daily_tasks, public.recorded_focus_sessions,
  public.account_deletion_requests from public, anon, authenticated;
