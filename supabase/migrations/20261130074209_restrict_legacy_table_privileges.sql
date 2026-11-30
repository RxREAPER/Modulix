-- Whole-table TRUNCATE bypasses RLS. Mobile and portal clients use row-level
-- DML only; retain those grants while removing this destructive privilege.
revoke truncate on table public.profiles, public.study_editions,
  public.time_logs, public.daily_tasks, public.recorded_focus_sessions,
  public.account_deletion_requests from public, anon, authenticated;
