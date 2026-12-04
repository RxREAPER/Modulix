-- Leaderboard scores come from synced focus logs, not editable profile counters.
-- Preserve any historic profile/log difference at cutover without modifying logs.
create schema if not exists modulix_private;
revoke all on schema modulix_private from public, anon, authenticated;
lock table public.profiles, public.time_logs in share row exclusive mode;
create table modulix_private.leaderboard_offsets (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  total_offset bigint not null,
  daily_offset bigint not null,
  weekly_offset bigint not null,
  monthly_offset bigint not null,
  day_key date not null,
  week_key date not null,
  month_key date not null
);
revoke all on modulix_private.leaderboard_offsets from public, anon, authenticated;

-- Periods follow the backend's India-time study-day convention and each
-- profile's configured start hour. Future-dated logs do not count prematurely.
create function modulix_private.leaderboard_log_totals()
returns table(user_id uuid, total_secs bigint, daily_secs bigint, weekly_secs bigint,
  monthly_secs bigint, day_key date, week_key date, month_key date)
language sql stable set search_path = '' as $fn$
  with periods as (
    select p.id, greatest(0, least(coalesce(p.day_start_hour,5),23)) as hour,
      (now() at time zone 'Asia/Kolkata') - make_interval(hours => greatest(0, least(coalesce(p.day_start_hour,5),23))) as study_now
    from public.profiles p
  )
  select p.id,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= extract(epoch from now())*1000),0)::bigint,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= extract(epoch from now())*1000 and l."timestamp" >= extract(epoch from ((date_trunc('day',p.study_now)+make_interval(hours => p.hour)) at time zone 'Asia/Kolkata'))*1000),0)::bigint,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= extract(epoch from now())*1000 and l."timestamp" >= extract(epoch from ((date_trunc('week',p.study_now)+make_interval(hours => p.hour)) at time zone 'Asia/Kolkata'))*1000),0)::bigint,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= extract(epoch from now())*1000 and l."timestamp" >= extract(epoch from ((date_trunc('month',p.study_now)+make_interval(hours => p.hour)) at time zone 'Asia/Kolkata'))*1000),0)::bigint,
    p.study_now::date, date_trunc('week',p.study_now)::date, date_trunc('month',p.study_now)::date
  from periods p left join public.time_logs l on l.user_id=p.id
  group by p.id,p.hour,p.study_now;
$fn$;
revoke all on function modulix_private.leaderboard_log_totals() from public, anon, authenticated;
-- Do not take a baseline for a live leaderboard account while its profile
-- credit and synced logs disagree; that could freeze an in-flight double credit
-- or omit an offline upload. Retry only after the inconsistency is understood.
do $guard$
begin
  if exists (
    select 1 from public.profiles p
    join modulix_private.leaderboard_log_totals() t on t.user_id=p.id
    where p.leaderboard_visible=true and (
      coalesce(p.total_study_secs,0)<>t.total_secs or
      coalesce(p.daily_study_secs,0)<>t.daily_secs or
      coalesce(p.weekly_study_secs,0)<>t.weekly_secs or
      coalesce(p.monthly_study_secs,0)<>t.monthly_secs)
  ) then
    raise exception 'Visible leaderboard totals and synced logs differ; inspect before cutover';
  end if;
end $guard$;
insert into modulix_private.leaderboard_offsets
select p.id, coalesce(p.total_study_secs,0)-t.total_secs,
  coalesce(p.daily_study_secs,0)-t.daily_secs,
  coalesce(p.weekly_study_secs,0)-t.weekly_secs,
  coalesce(p.monthly_study_secs,0)-t.monthly_secs,
  t.day_key,t.week_key,t.month_key
from public.profiles p join modulix_private.leaderboard_log_totals() t on t.user_id=p.id;

create function modulix_private.clear_leaderboard_offset_after_log_delete()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  if not exists (select 1 from public.time_logs where user_id=old.user_id) then
    delete from modulix_private.leaderboard_offsets where user_id=old.user_id;
  end if;
  return old;
end $fn$;
revoke all on function modulix_private.clear_leaderboard_offset_after_log_delete() from public, anon, authenticated;
create trigger clear_leaderboard_offset_after_log_delete after delete on public.time_logs
for each row execute function modulix_private.clear_leaderboard_offset_after_log_delete();

-- Legacy accounts can have historic credit but no synced rows. Their existing
-- clear-history path sets every profile counter to zero after deleting logs.
create function modulix_private.clear_empty_leaderboard_offset()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  if coalesce(new.total_study_secs,0)=0 and coalesce(new.daily_study_secs,0)=0
    and coalesce(new.weekly_study_secs,0)=0 and coalesce(new.monthly_study_secs,0)=0
    and (coalesce(old.total_study_secs,0)<>0 or coalesce(old.daily_study_secs,0)<>0
      or coalesce(old.weekly_study_secs,0)<>0 or coalesce(old.monthly_study_secs,0)<>0)
    and not exists (select 1 from public.time_logs where user_id=new.id) then
    delete from modulix_private.leaderboard_offsets where user_id=new.id;
  end if;
  return new;
end $fn$;
revoke all on function modulix_private.clear_empty_leaderboard_offset() from public, anon, authenticated;
create trigger clear_empty_leaderboard_offset after update of total_study_secs,daily_study_secs,weekly_study_secs,monthly_study_secs on public.profiles
for each row execute function modulix_private.clear_empty_leaderboard_offset();

create or replace function public.get_leaderboard_bundle(p_user_id uuid default null::uuid, p_limit integer default 20)
returns jsonb language sql stable security definer set search_path = '' as $fn$
  with scores as materialized (
    select p.id, p.leaderboard_visible,
      coalesce(nullif(trim(p.doctor_name),''),nullif(trim(p.display_name),''),'User '||right(p.id::text,4)) as name,
      coalesce(p.avatar_color_id,'indigo') as color, coalesce(p.avatar_icon_id,'letter') as icon,
      greatest(0,t.total_secs+coalesce(o.total_offset,0)) as total,
      greatest(0,t.daily_secs+case when o.day_key=t.day_key then coalesce(o.daily_offset,0) else 0 end) as daily,
      greatest(0,t.weekly_secs+case when o.week_key=t.week_key then coalesce(o.weekly_offset,0) else 0 end) as weekly,
      greatest(0,t.monthly_secs+case when o.month_key=t.month_key then coalesce(o.monthly_offset,0) else 0 end) as monthly
    from public.profiles p join modulix_private.leaderboard_log_totals() t on t.user_id=p.id
      left join modulix_private.leaderboard_offsets o on o.user_id=p.id
    where p.leaderboard_visible=true or (p_user_id is not null and p.id=p_user_id and p.id=(select auth.uid()))
  ), visible as materialized (select * from scores where leaderboard_visible=true),
  self as (select * from scores where id=p_user_id and id=(select auth.uid()))
  select jsonb_build_object(
    'daily',coalesce((select jsonb_agg(jsonb_build_array(id,name,daily,color,icon,total) order by daily desc,total desc,id) from (select * from visible order by daily desc,total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'weekly',coalesce((select jsonb_agg(jsonb_build_array(id,name,weekly,color,icon,total) order by weekly desc,total desc,id) from (select * from visible order by weekly desc,total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'monthly',coalesce((select jsonb_agg(jsonb_build_array(id,name,monthly,color,icon,total) order by monthly desc,total desc,id) from (select * from visible order by monthly desc,total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'yearly',coalesce((select jsonb_agg(jsonb_build_array(id,name,total,color,icon,total) order by total desc,id) from (select * from visible order by total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'total_users',(select count(*) from visible),
    'user_standing',(select jsonb_build_object(
      'daily_rank',(select count(*)+1 from visible where daily>s.daily),
      'weekly_rank',(select count(*)+1 from visible where weekly>s.weekly),
      'monthly_rank',(select count(*)+1 from visible where monthly>s.monthly),
      'yearly_rank',(select count(*)+1 from visible where total>s.total),
      'daily_secs',s.daily,'weekly_secs',s.weekly,'monthly_secs',s.monthly,'total_secs',s.total) from self s)
  );
$fn$;
revoke execute on function public.get_leaderboard_bundle(uuid,integer) from public;
grant execute on function public.get_leaderboard_bundle(uuid,integer) to anon, authenticated, service_role;
