-- Serialize credits and reject negative, zero, missing-ID and overlong sessions.
create or replace function public.record_focus_session(p_user_id uuid, p_session_secs integer, p_session_id text default null::text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_auth_uid uuid;
  v_updated record;
  v_clamped_secs integer;
  v_user_profile record;
  v_tz text := 'Asia/Kolkata';
  v_day_start_hour integer := 5;
  v_study_now timestamp;
  v_curr_day text;
  v_curr_week text;
  v_curr_month text;
  v_new_daily integer;
  v_new_weekly integer;
  v_new_monthly integer;
begin
  -- IDOR Protection: Enforce caller ownership when executed via client JWT
  v_auth_uid := (select auth.uid());
  if v_auth_uid is not null and v_auth_uid <> p_user_id then
    return jsonb_build_object('status', 'error', 'message', 'Unauthorized: User ID mismatch');
  end if;

  if p_session_secs is null or p_session_secs <= 0 or p_session_secs > 86400 or p_session_id is null or btrim(p_session_id) = '' then
    return jsonb_build_object('status', 'error', 'message', 'Invalid session');
  end if;
  v_clamped_secs := p_session_secs;

  -- Serialize all credits for one profile before the idempotency check.
  perform 1 from public.profiles where id = p_user_id for update;
  if not found then
    return jsonb_build_object('status', 'error', 'message', 'User profile not found');
  end if;

  if p_session_id is not null and p_session_id <> '' then
    if exists (
      select 1 from public.recorded_focus_sessions
      where session_id = p_session_id
    ) then
      select id, display_name, daily_study_secs, weekly_study_secs, monthly_study_secs, total_study_secs
      into v_updated
      from public.profiles
      where id = p_user_id;

      return jsonb_build_object(
        'status', 'duplicate_ignored',
        'profile', row_to_json(v_updated)
      );
    end if;

    insert into public.recorded_focus_sessions (session_id, user_id, session_secs)
    values (p_session_id, p_user_id, v_clamped_secs)
    on conflict (session_id) do nothing;
    if not found then
      return jsonb_build_object('status', 'duplicate_ignored');
    end if;
  end if;

  select id, day_start_hour, daily_study_secs, weekly_study_secs, monthly_study_secs, total_study_secs,
         last_study_day, last_study_week, last_study_month
  into v_user_profile
  from public.profiles
  where id = p_user_id;

  if v_user_profile.id is null then
    return jsonb_build_object('status', 'error', 'message', 'User profile not found');
  end if;

  v_day_start_hour := coalesce(v_user_profile.day_start_hour, 5);
  v_study_now := (now() at time zone v_tz) - (v_day_start_hour || ' hours')::interval;
  v_curr_day := to_char(v_study_now, 'YYYY-MM-DD');
  v_curr_week := to_char(v_study_now, 'IYYY-IW');
  v_curr_month := to_char(v_study_now, 'YYYY-MM');

  if v_user_profile.last_study_day is null or v_user_profile.last_study_day <> v_curr_day then
    v_new_daily := greatest(0, v_clamped_secs);
  else
    v_new_daily := greatest(0, v_user_profile.daily_study_secs + v_clamped_secs);
  end if;

  if v_user_profile.last_study_week is null or v_user_profile.last_study_week <> v_curr_week then
    v_new_weekly := greatest(0, v_clamped_secs);
  else
    v_new_weekly := greatest(0, v_user_profile.weekly_study_secs + v_clamped_secs);
  end if;

  if v_user_profile.last_study_month is null or v_user_profile.last_study_month <> v_curr_month then
    v_new_monthly := greatest(0, v_clamped_secs);
  else
    v_new_monthly := greatest(0, v_user_profile.monthly_study_secs + v_clamped_secs);
  end if;

  update public.profiles
  set
    daily_study_secs = v_new_daily,
    weekly_study_secs = v_new_weekly,
    monthly_study_secs = v_new_monthly,
    total_study_secs = greatest(0, total_study_secs + v_clamped_secs),
    last_study_day = v_curr_day,
    last_study_week = v_curr_week,
    last_study_month = v_curr_month,
    updated_at = timezone('utc'::text, now())
  where id = p_user_id
  returning id, display_name, daily_study_secs, weekly_study_secs, monthly_study_secs, total_study_secs
  into v_updated;

  return jsonb_build_object(
    'status', 'recorded',
    'profile', row_to_json(v_updated)
  );
end;
$function$;

