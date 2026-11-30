-- Limit profile rows to their owner; expose only the existing leaderboard projection.
create or replace function public.get_leaderboard_bundle(p_user_id uuid default null::uuid, p_limit integer default 20)
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare
  v_limit int := greatest(1, least(coalesce(p_limit, 20), 100));
  v_daily jsonb;
  v_weekly jsonb;
  v_monthly jsonb;
  v_yearly jsonb;
  v_user_stats jsonb := null;
  v_total_users int := 0;
begin
  select coalesce(jsonb_agg(
    jsonb_build_array(
      p.id,
      coalesce(nullif(trim(p.doctor_name), ''), nullif(trim(p.display_name), ''), 'User ' || right(p.id::text, 4)),
      p.daily_study_secs,
      coalesce(p.avatar_color_id, 'indigo'),
      coalesce(p.avatar_icon_id, 'letter'),
      p.total_study_secs
    )
  ), '[]'::jsonb)
  into v_daily
  from (
    select id, display_name, doctor_name, daily_study_secs, avatar_color_id, avatar_icon_id, total_study_secs
    from public.profiles
    where leaderboard_visible = true
    order by daily_study_secs desc, total_study_secs desc
    limit v_limit
  ) p;

  select coalesce(jsonb_agg(
    jsonb_build_array(
      p.id,
      coalesce(nullif(trim(p.doctor_name), ''), nullif(trim(p.display_name), ''), 'User ' || right(p.id::text, 4)),
      p.weekly_study_secs,
      coalesce(p.avatar_color_id, 'indigo'),
      coalesce(p.avatar_icon_id, 'letter'),
      p.total_study_secs
    )
  ), '[]'::jsonb)
  into v_weekly
  from (
    select id, display_name, doctor_name, weekly_study_secs, avatar_color_id, avatar_icon_id, total_study_secs
    from public.profiles
    where leaderboard_visible = true
    order by weekly_study_secs desc, total_study_secs desc
    limit v_limit
  ) p;

  select coalesce(jsonb_agg(
    jsonb_build_array(
      p.id,
      coalesce(nullif(trim(p.doctor_name), ''), nullif(trim(p.display_name), ''), 'User ' || right(p.id::text, 4)),
      p.monthly_study_secs,
      coalesce(p.avatar_color_id, 'indigo'),
      coalesce(p.avatar_icon_id, 'letter'),
      p.total_study_secs
    )
  ), '[]'::jsonb)
  into v_monthly
  from (
    select id, display_name, doctor_name, monthly_study_secs, avatar_color_id, avatar_icon_id, total_study_secs
    from public.profiles
    where leaderboard_visible = true
    order by monthly_study_secs desc, total_study_secs desc
    limit v_limit
  ) p;

  select coalesce(jsonb_agg(
    jsonb_build_array(
      p.id,
      coalesce(nullif(trim(p.doctor_name), ''), nullif(trim(p.display_name), ''), 'User ' || right(p.id::text, 4)),
      p.total_study_secs,
      coalesce(p.avatar_color_id, 'indigo'),
      coalesce(p.avatar_icon_id, 'letter'),
      p.total_study_secs
    )
  ), '[]'::jsonb)
  into v_yearly
  from (
    select id, display_name, doctor_name, total_study_secs, avatar_color_id, avatar_icon_id
    from public.profiles
    where leaderboard_visible = true
    order by total_study_secs desc
    limit v_limit
  ) p;

  select count(*) into v_total_users
  from public.profiles
  where leaderboard_visible = true;

  if p_user_id is not null and p_user_id = (select auth.uid()) then
    with user_row as (
      select daily_study_secs, weekly_study_secs, monthly_study_secs, total_study_secs
      from public.profiles
      where id = p_user_id
    )
    select jsonb_build_object(
      'daily_rank', (select count(*) + 1 from public.profiles where leaderboard_visible = true and daily_study_secs > u.daily_study_secs),
      'weekly_rank', (select count(*) + 1 from public.profiles where leaderboard_visible = true and weekly_study_secs > u.weekly_study_secs),
      'monthly_rank', (select count(*) + 1 from public.profiles where leaderboard_visible = true and monthly_study_secs > u.monthly_study_secs),
      'yearly_rank', (select count(*) + 1 from public.profiles where leaderboard_visible = true and total_study_secs > u.total_study_secs),
      'daily_secs', u.daily_study_secs,
      'weekly_secs', u.weekly_study_secs,
      'monthly_secs', u.monthly_study_secs,
      'total_secs', u.total_study_secs
    )
    into v_user_stats
    from user_row u;
  end if;

  return jsonb_build_object(
    'daily', v_daily,
    'weekly', v_weekly,
    'monthly', v_monthly,
    'yearly', v_yearly,
    'total_users', v_total_users,
    'user_standing', v_user_stats
  );
end;
$function$;

revoke execute on function public.get_leaderboard_bundle(uuid, integer) from public;
grant execute on function public.get_leaderboard_bundle(uuid, integer) to anon, authenticated, service_role;
drop policy if exists "Public leaderboard profiles viewable by all" on public.profiles;
create policy "Owners can read their profile" on public.profiles for select to authenticated using ((select auth.uid()) = id);
