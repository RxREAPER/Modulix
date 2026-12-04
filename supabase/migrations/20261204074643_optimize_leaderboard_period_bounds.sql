create or replace function modulix_private.leaderboard_log_totals()
returns table(user_id uuid, total_secs bigint, daily_secs bigint, weekly_secs bigint,
  monthly_secs bigint, day_key date, week_key date, month_key date)
language sql stable set search_path = '' as $fn$
  with periods as materialized (
    select p.id, greatest(0, least(coalesce(p.day_start_hour,5),23)) as hour,
      (now() at time zone 'Asia/Kolkata') - make_interval(hours => greatest(0, least(coalesce(p.day_start_hour,5),23))) as study_now
    from public.profiles p
  ), bounds as materialized (
    select p.id,p.study_now::date as day_key,date_trunc('week',p.study_now)::date as week_key,date_trunc('month',p.study_now)::date as month_key,
      extract(epoch from now())*1000 as now_ms,
      extract(epoch from ((date_trunc('day',p.study_now)+make_interval(hours=>p.hour)) at time zone 'Asia/Kolkata'))*1000 as day_ms,
      extract(epoch from ((date_trunc('week',p.study_now)+make_interval(hours=>p.hour)) at time zone 'Asia/Kolkata'))*1000 as week_ms,
      extract(epoch from ((date_trunc('month',p.study_now)+make_interval(hours=>p.hour)) at time zone 'Asia/Kolkata'))*1000 as month_ms
    from periods p
  )
  select p.id,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= p.now_ms),0)::bigint,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= p.now_ms and l."timestamp" >= p.day_ms),0)::bigint,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= p.now_ms and l."timestamp" >= p.week_ms),0)::bigint,
    coalesce(sum(greatest(0,l.duration_secs)) filter (where l."timestamp" <= p.now_ms and l."timestamp" >= p.month_ms),0)::bigint,
    p.day_key,p.week_key,p.month_key
  from bounds p left join public.time_logs l on l.user_id=p.id
  group by p.id,p.day_key,p.week_key,p.month_key;
$fn$;
