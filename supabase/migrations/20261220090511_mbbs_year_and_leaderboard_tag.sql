-- Add MBBS-only academic profile columns and project mbbs_year at tuple index 6
-- of get_leaderboard_bundle (preserving legacy indices 0..5 for older clients).
alter table public.profiles
  add column if not exists mbbs_year text,
  add column if not exists target_exam text,
  add column if not exists target_exam_date date;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_mbbs_year_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_mbbs_year_check
      check (mbbs_year is null or mbbs_year in (
        'first_year', 'second_year', 'third_year',
        'final_year', 'intern', 'post_intern'
      ));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_target_exam_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_target_exam_check
      check (target_exam is null or target_exam in (
        'university_profs', 'neet_pg', 'ini_cet', 'fmge'
      ));
  end if;
end $$;

create or replace function public.get_leaderboard_bundle(p_user_id uuid default null::uuid, p_limit integer default 20)
returns jsonb language sql stable security definer set search_path = '' as $fn$
  with scores as materialized (
    select p.id, p.leaderboard_visible,
      coalesce(nullif(trim(p.doctor_name),''),nullif(trim(p.display_name),''),'User '||right(p.id::text,4)) as name,
      coalesce(p.avatar_color_id,'indigo') as color,
      coalesce(p.avatar_icon_id,'letter') as icon,
      p.mbbs_year as mbbs_year,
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
    'daily',coalesce((select jsonb_agg(jsonb_build_array(id,name,daily,color,icon,total,mbbs_year) order by daily desc,total desc,id) from (select * from visible order by daily desc,total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'weekly',coalesce((select jsonb_agg(jsonb_build_array(id,name,weekly,color,icon,total,mbbs_year) order by weekly desc,total desc,id) from (select * from visible order by weekly desc,total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'monthly',coalesce((select jsonb_agg(jsonb_build_array(id,name,monthly,color,icon,total,mbbs_year) order by monthly desc,total desc,id) from (select * from visible order by monthly desc,total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'yearly',coalesce((select jsonb_agg(jsonb_build_array(id,name,total,color,icon,total,mbbs_year) order by total desc,id) from (select * from visible order by total desc,id limit greatest(1,least(coalesce(p_limit,20),100))) v),'[]'::jsonb),
    'total_users',(select count(*) from visible),
    'user_standing',(select jsonb_build_object(
      'daily_rank',(select count(*)+1 from visible where daily>s.daily),
      'weekly_rank',(select count(*)+1 from visible where weekly>s.weekly),
      'monthly_rank',(select count(*)+1 from visible where monthly>s.monthly),
      'yearly_rank',(select count(*)+1 from visible where total>s.total),
      'daily_secs',s.daily,'weekly_secs',s.weekly,'monthly_secs',s.monthly,'total_secs',s.total,
      'mbbs_year',s.mbbs_year) from self s)
  );
$fn$;
revoke execute on function public.get_leaderboard_bundle(uuid,integer) from public;
grant execute on function public.get_leaderboard_bundle(uuid,integer) to anon, authenticated, service_role;
