-- CodePeak duel: run once in Supabase SQL Editor.
create table if not exists public.duel_rooms (
 id uuid primary key default gen_random_uuid(),
 code text unique not null,
 host uuid not null references auth.users(id),
 guest uuid references auth.users(id),
 problem_id bigint not null,
 started_at timestamptz,
 created_at timestamptz not null default now(),
 winner uuid references auth.users(id)
);
alter table public.duel_rooms enable row level security;
revoke all on public.duel_rooms from anon, authenticated;
create or replace function public.duel_action(p_action text, p_code text default null, p_problem bigint default null)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare u uuid:=auth.uid(); r public.duel_rooms; c text; w uuid;
begin
 if u is null then raise exception 'Hesaba daxil ol'; end if;
 if p_action='create' then
  if p_problem is null or not exists(select 1 from public.problems where id=p_problem) then raise exception 'Məsələ tapılmadı'; end if;
  c:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,12));
  insert into public.duel_rooms(code,host,problem_id) values(c,u,p_problem) returning * into r;
 elsif p_action in ('join','status','leave') then
  select * into r from public.duel_rooms where code=upper(trim(p_code)) for update;
  if not found then raise exception 'Otaq tapılmadı'; end if;
  if p_action='join' and u<>r.host and (r.guest is null or r.guest=u) then
   if r.guest is null then
    if r.created_at < now()-interval '1 hour' then raise exception 'Otağın vaxtı bitib'; end if;
    update public.duel_rooms set guest=u,started_at=now() where id=r.id returning * into r;
   end if;
  end if;
  if u<>r.host and (r.guest is null or u<>r.guest) then raise exception 'Bu otağa giriş yoxdur'; end if;
  if p_action='leave' then
   if r.guest is null and r.host=u then delete from public.duel_rooms where id=r.id; return '{"left":true}'::jsonb; end if;
   raise exception 'Başlamış dueldən çıxmaq mümkün deyil';
  end if;
 else raise exception 'Yanlış əməliyyat'; end if;
 if r.started_at is not null and r.winner is null then
  select s.user_id into w from public.submissions s where s.problem_id=r.problem_id and s.accepted=true and s.user_id in (r.host,r.guest) and s.created_at>=r.started_at order by s.created_at,s.user_id limit 1;
  if w is not null then update public.duel_rooms set winner=w where id=r.id returning * into r; end if;
 end if;
 return jsonb_build_object('code',r.code,'problem_id',r.problem_id,'host',r.host,'guest',r.guest,'started_at',r.started_at,'winner',r.winner);
end $$;
revoke all on function public.duel_action(text,text,bigint) from public,anon;
grant execute on function public.duel_action(text,text,bigint) to authenticated;
