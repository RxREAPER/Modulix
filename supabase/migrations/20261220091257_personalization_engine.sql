-- Phase 3: Adaptive Study Style / Personalization Engine schema, RLS, Realtime & RPCs.
create table if not exists public.user_personalization (
  user_id uuid primary key references auth.users(id) on delete cascade,
  study_style text not null default 'balanced'
    check (study_style in ('balanced','focus_goal','planner','syllabus')),
  style_source text not null default 'manual'
    check (style_source in ('manual','adaptive_suggestion','onboarding')),
  pinned_subject_ids text[] not null default '{}',
  home_section_order jsonb not null default '[]'::jsonb
    check (jsonb_typeof(home_section_order) = 'array'),
  home_module_overrides jsonb not null default '{}'::jsonb
    check (jsonb_typeof(home_module_overrides) = 'object'),
  timer_defaults jsonb not null default '{}'::jsonb
    check (jsonb_typeof(timer_defaults) = 'object'),
  daily_focus_target_mins integer
    check (daily_focus_target_mins is null or (daily_focus_target_mins between 15 and 960)),
  preferred_study_days smallint[] not null default '{1,2,3,4,5,6,7}',
  chronotype text not null default 'standard'
    check (chronotype in ('early_bird','standard','night_owl')),
  reminder_tone text not null default 'balanced'
    check (reminder_tone in ('gentle','balanced','quiet')),
  suggestion_cooldown_until timestamptz,
  schema_version integer not null default 1,
  updated_at timestamptz not null default now(),
  constraint user_personalization_pinned_cap
    check (array_length(pinned_subject_ids, 1) is null or array_length(pinned_subject_ids, 1) <= 6)
);

alter table public.user_personalization enable row level security;
revoke all on table public.user_personalization from public, anon, authenticated;
grant select, insert, update, delete on table public.user_personalization to authenticated;

create policy user_personalization_select on public.user_personalization
  for select to authenticated using ((select auth.uid()) = user_id);
create policy user_personalization_insert on public.user_personalization
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy user_personalization_update on public.user_personalization
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy user_personalization_delete on public.user_personalization
  for delete to authenticated using ((select auth.uid()) = user_id);

do $$
begin
  alter publication supabase_realtime add table public.user_personalization;
exception when duplicate_object then null;
end $$;

create table if not exists public.personalization_snapshots (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_days integer not null default 28 check (window_days between 7 and 90),
  total_sessions integer not null default 0,
  total_focus_secs bigint not null default 0,
  solo_goal_share numeric(5,4) not null default 0,
  task_project_share numeric(5,4) not null default 0,
  syllabus_share numeric(5,4) not null default 0,
  peak_focus_hour smallint check (peak_focus_hour is null or peak_focus_hour between 0 and 23),
  avg_session_mins integer not null default 0,
  active_days_last_7 smallint not null default 0 check (active_days_last_7 between 0 and 7),
  suggested_style text not null default 'balanced'
    check (suggested_style in ('balanced','focus_goal','planner','syllabus')),
  confidence numeric(4,3) not null default 0 check (confidence between 0 and 1),
  reasons jsonb not null default '[]'::jsonb,
  computed_at timestamptz not null default now()
);

alter table public.personalization_snapshots enable row level security;
revoke all on table public.personalization_snapshots from public, anon, authenticated;
grant select, delete on table public.personalization_snapshots to authenticated;

create policy personalization_snapshots_select on public.personalization_snapshots
  for select to authenticated using ((select auth.uid()) = user_id);
create policy personalization_snapshots_delete on public.personalization_snapshots
  for delete to authenticated using ((select auth.uid()) = user_id);

create table if not exists public.user_style_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  event_type text not null check (event_type in (
    'style_changed','suggestion_accepted','suggestion_dismissed',
    'layout_customized','pins_updated','goal_target_updated'
  )),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_user_style_events_user_created
  on public.user_style_events (user_id, created_at desc);

alter table public.user_style_events enable row level security;
revoke all on table public.user_style_events from public, anon, authenticated;
grant select, insert, delete on table public.user_style_events to authenticated;

create policy user_style_events_select on public.user_style_events
  for select to authenticated using ((select auth.uid()) = user_id);
create policy user_style_events_insert on public.user_style_events
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy user_style_events_delete on public.user_style_events
  for delete to authenticated using ((select auth.uid()) = user_id);

create or replace function public.get_personalization_bundle()
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $fn$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'personalization', (
      select to_jsonb(up)
      from public.user_personalization up
      where up.user_id = v_uid
    ),
    'snapshot', (
      select to_jsonb(ps)
      from public.personalization_snapshots ps
      where ps.user_id = v_uid
    ),
    'active_goals_count', (
      select count(*)::int
      from public.task_records tr
      where tr.user_id = v_uid
        and tr.kind = 'goal'
        and tr.deleted = false
        and coalesce((tr.payload->>'is_active')::int, 1) = 1
    )
  );
end;
$fn$;

revoke execute on function public.get_personalization_bundle() from public, anon;
grant execute on function public.get_personalization_bundle() to authenticated;

create or replace function public.recompute_personalization_snapshot(p_window_days integer default 28)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := (select auth.uid());
  v_window int := greatest(7, least(coalesce(p_window_days, 28), 90));
  v_start_hour int := 5;
  v_now_ms bigint := (extract(epoch from now()) * 1000)::bigint;
  v_since_ms bigint;
  v_last7_ms bigint;
  v_total_sessions int := 0;
  v_total_secs bigint := 0;
  v_solo_secs bigint := 0;
  v_task_secs bigint := 0;
  v_syllabus_secs bigint := 0;
  v_solo_share numeric(5,4) := 0;
  v_task_share numeric(5,4) := 0;
  v_syllabus_share numeric(5,4) := 0;
  v_peak_hour smallint := null;
  v_avg_mins int := 0;
  v_active_days7 smallint := 0;
  v_suggested text := 'balanced';
  v_confidence numeric(4,3) := 0;
  v_reasons jsonb := '[]'::jsonb;
  v_row jsonb;
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select greatest(0, least(coalesce(p.day_start_hour, 5), 23))
    into v_start_hour
  from public.profiles p
  where p.id = v_uid;
  v_start_hour := coalesce(v_start_hour, 5);

  v_since_ms := v_now_ms - (v_window::bigint * 86400000);
  v_last7_ms := (extract(epoch from (
    (date_trunc('day', (now() at time zone 'Asia/Kolkata') - make_interval(hours => v_start_hour))
      - interval '6 days' + make_interval(hours => v_start_hour)) at time zone 'Asia/Kolkata'
  )) * 1000)::bigint;

  select
    count(*)::int,
    coalesce(sum(greatest(0, l.duration_secs)), 0)::bigint,
    coalesce(sum(greatest(0, l.duration_secs)) filter (
      where (l.goal_id is not null and l.goal_id <> '')
         or ((l.task_id is null or l.task_id = '')
             and (l.project_id is null or l.project_id = '')
             and (l.topic_id is null or l.topic_id = ''))
    ), 0)::bigint,
    coalesce(sum(greatest(0, l.duration_secs)) filter (
      where ((l.task_id is not null and l.task_id <> '')
             or (l.project_id is not null and l.project_id <> ''))
        and (l.goal_id is null or l.goal_id = '')
    ), 0)::bigint,
    coalesce(sum(greatest(0, l.duration_secs)) filter (
      where (l.topic_id is not null and l.topic_id <> '')
        and (l.task_id is null or l.task_id = '')
        and (l.project_id is null or l.project_id = '')
        and (l.goal_id is null or l.goal_id = '')
    ), 0)::bigint
  into v_total_sessions, v_total_secs, v_solo_secs, v_task_secs, v_syllabus_secs
  from public.time_logs l
  where l.user_id = v_uid
    and l.duration_secs > 0
    and l."timestamp" <= v_now_ms
    and l."timestamp" >= v_since_ms;

  if v_total_secs > 0 then
    v_solo_share := least(1, round((v_solo_secs::numeric / v_total_secs::numeric), 4));
    v_task_share := least(1, round((v_task_secs::numeric / v_total_secs::numeric), 4));
    v_syllabus_share := least(1, round((v_syllabus_secs::numeric / v_total_secs::numeric), 4));
  end if;

  if v_total_sessions > 0 then
    v_avg_mins := round((v_total_secs::numeric / v_total_sessions::numeric) / 60.0)::int;
  end if;

  select extract(hour from (to_timestamp(l."timestamp" / 1000.0) at time zone 'Asia/Kolkata'))::smallint
    into v_peak_hour
  from public.time_logs l
  where l.user_id = v_uid
    and l.duration_secs > 0
    and l."timestamp" <= v_now_ms
    and l."timestamp" >= v_since_ms
  group by 1
  order by sum(l.duration_secs) desc, 1 asc
  limit 1;

  select least(7, count(distinct date_trunc(
    'day',
    (to_timestamp(l."timestamp" / 1000.0) at time zone 'Asia/Kolkata') - make_interval(hours => v_start_hour)
  )))::smallint
    into v_active_days7
  from public.time_logs l
  where l.user_id = v_uid
    and l.duration_secs > 0
    and l."timestamp" <= v_now_ms
    and l."timestamp" >= v_last7_ms;

  if v_total_sessions >= 5 and v_total_secs > 0 then
    if v_solo_share >= 0.60 and v_solo_share >= v_task_share and v_solo_share >= v_syllabus_share then
      v_suggested := 'focus_goal';
      v_confidence := least(0.950, round(0.55 + (v_solo_share - 0.50) * 0.85, 3));
      v_reasons := jsonb_build_array(
        round(v_solo_share * 100)::int || '% of your recent focus was solo or goal-based'
      );
    elsif v_task_share >= 0.55 and v_task_share >= v_syllabus_share then
      v_suggested := 'planner';
      v_confidence := least(0.950, round(0.55 + (v_task_share - 0.45) * 0.80, 3));
      v_reasons := jsonb_build_array(
        round(v_task_share * 100)::int || '% of your recent focus was linked to tasks or projects'
      );
    elsif v_syllabus_share >= 0.50 then
      v_suggested := 'syllabus';
      v_confidence := least(0.950, round(0.55 + (v_syllabus_share - 0.40) * 0.80, 3));
      v_reasons := jsonb_build_array(
        round(v_syllabus_share * 100)::int || '% of your recent focus followed syllabus modules'
      );
    else
      v_suggested := 'balanced';
      v_confidence := 0.500;
      v_reasons := jsonb_build_array('Your study mix uses solo focus, tasks, and syllabus evenly');
    end if;
  else
    v_suggested := 'balanced';
    v_confidence := 0;
    v_reasons := jsonb_build_array('Log a few more study sessions to unlock adaptive suggestions');
  end if;

  insert into public.personalization_snapshots (
    user_id, window_days, total_sessions, total_focus_secs,
    solo_goal_share, task_project_share, syllabus_share,
    peak_focus_hour, avg_session_mins, active_days_last_7,
    suggested_style, confidence, reasons, computed_at
  ) values (
    v_uid, v_window, v_total_sessions, v_total_secs,
    v_solo_share, v_task_share, v_syllabus_share,
    v_peak_hour, v_avg_mins, v_active_days7,
    v_suggested, v_confidence, v_reasons, now()
  )
  on conflict (user_id) do update set
    window_days = excluded.window_days,
    total_sessions = excluded.total_sessions,
    total_focus_secs = excluded.total_focus_secs,
    solo_goal_share = excluded.solo_goal_share,
    task_project_share = excluded.task_project_share,
    syllabus_share = excluded.syllabus_share,
    peak_focus_hour = excluded.peak_focus_hour,
    avg_session_mins = excluded.avg_session_mins,
    active_days_last_7 = excluded.active_days_last_7,
    suggested_style = excluded.suggested_style,
    confidence = excluded.confidence,
    reasons = excluded.reasons,
    computed_at = excluded.computed_at
  returning to_jsonb(personalization_snapshots.*) into v_row;

  return v_row;
end;
$fn$;

revoke execute on function public.recompute_personalization_snapshot(integer) from public, anon;
grant execute on function public.recompute_personalization_snapshot(integer) to authenticated;
