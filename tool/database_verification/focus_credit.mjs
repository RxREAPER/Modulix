// Run with PGLITE_MODULE pointing at @electric-sql/pglite's installed entry.
import { readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
const { PGlite } = await import(pathToFileURL(process.env.PGLITE_MODULE).href);
const db = new PGlite();
await db.exec(`create role authenticated; create schema auth; create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$; create table public.profiles(id uuid primary key, display_name text, day_start_hour int default 5, daily_study_secs int default 0, weekly_study_secs int default 0, monthly_study_secs int default 0, total_study_secs int default 0, last_study_day text, last_study_week text, last_study_month text, updated_at timestamptz); create table public.recorded_focus_sessions(session_id text primary key,user_id uuid not null,session_secs int not null); insert into public.profiles(id) values('00000000-0000-0000-0000-000000000001'),('00000000-0000-0000-0000-000000000002');`);
await db.exec(await readFile(process.argv[2], 'utf8'));
await db.exec("grant usage on schema public,auth to authenticated; grant execute on function public.record_focus_session(uuid,integer,text) to authenticated; set role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',false)");
const call=async(id,seconds,key)=>(await db.query('select public.record_focus_session($1,$2,$3) as result',[id,seconds,key])).rows[0].result;
const id='00000000-0000-0000-0000-000000000001';
for (const [seconds,key] of [[-1,'a'],[0,'b'],[86401,'c'],[60,null],[60,'']]) assert.equal((await call(id,seconds,key)).status,'error');
assert.equal((await call('00000000-0000-0000-0000-000000000002',60,'x')).status,'error');
assert.equal((await call(id,60,'x')).status,'recorded');
assert.equal((await call(id,60,'x')).status,'duplicate_ignored');
assert.equal((await call(id,70,'y')).profile.total_study_secs,130);
console.log('Focus credit fixture passed: invalid values, ownership, duplicate and accumulation');
await db.close();
