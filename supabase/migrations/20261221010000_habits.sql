-- New fields have defaults so existing assignments and 3.0 backups remain readable.
alter table study_private.assignments
  add column origin text default 'due',
  add column original_due date,
  add column carried jsonb default '{}',
  add column light integer[];

create table study_private.habit_days (
  user_id uuid references public.users on delete cascade, day date,
  goal int not null default 0, done int not null default 0, remaining int not null default 0,
  full_done boolean default false, overdue int, primary key(user_id,day)
);
create table study_private.practice_answers (
  user_id uuid references public.users on delete cascade, day date,
  target_id uuid, version uuid, hole int, grade int not null,
  primary key(user_id,day,target_id,version,hole)
);
create table study_private.reminders (
  user_id uuid primary key references public.users on delete cascade,
  email time, push time
);
create table study_private.devices (
  endpoint text primary key, user_id uuid references public.users on delete cascade,
  subscription jsonb not null
);
create table study_private.deliveries (
  user_id uuid references public.users on delete cascade, day date, channel text, destination text,
  token uuid unique default gen_random_uuid(), status text default 'pending',
  primary key(user_id,day,channel,destination)
);
revoke all on study_private.habit_days, study_private.practice_answers, study_private.reminders,
  study_private.devices, study_private.deliveries from public,anon,authenticated;

create function study_private.questions(parts jsonb) returns int[] language sql immutable set search_path='' as $$
  select case when cardinality(h)>0 then h else array[0] end from (select study_private.holes(parts) h) q
$$;

-- Build the light subset once. Carried grades complete a source but earn no credit today.
create function study_private.plan_habits(u uuid, extra boolean default false) returns void
language plpgsql set search_path=study_private,pg_temp as $$
declare
  d date:=today(); n int; wanted int; missing int; lim int; kind text; candidate record;
  c public.cards; parts jsonb; old assignments; a assignments; carry jsonb;
begin
  select coalesce(daily_quota,15) into lim from public.users where id=u;
  -- Recheck failed holes before daily() fills the remaining slots.
  if not extra and not exists(select from assignments where user_id=u and day=d) then
    insert into assignments(user_id,target_id,day,card_id,version,position,title,category,card_type,rank,layout,answer,origin,original_due)
      select u,x.target_id,d,x.card_id,x.version,row_number() over(order by x.position),x.title,x.category,
        x.card_type,x.rank,(select jsonb_agg(case when jsonb_typeof(p)='object' and
          x.grades->(p->>'hole') is distinct from '0'::jsonb then p->'answer' else p end order by j)
          from jsonb_array_elements(x.layout) with ordinality elem(p,j)),x.answer,'check',t.next_review
      from assignments x join targets t on t.id=x.target_id and t.version=x.version
      join public.cards card on card.id=x.card_id and card.study_archived_at is null
      where x.user_id=u and x.day=d-1 and x.completed_at is not null and x.origin in ('fill','auto','check')
        and t.next_review>d and exists(select from jsonb_each(x.grades) g where g.value='0')
      order by x.position limit lim;
  end if;
  if not extra and not exists(select from assignments where day=d and user_id=u and origin='extra') then
    perform daily(u);
  end if;
  select count(*) into n from assignments where user_id=u and day=d and origin is distinct from 'extra';
  select count(distinct p.target_id) into missing from assignments p join targets t on t.id=p.target_id
    join active_targets(u) live on live.id=t.id
    where p.user_id=u and p.origin='extra' and p.completed_at is not null
      and p.original_due=d and t.next_review>d and t.version=p.version;
  if not extra and exists(select from assignments where user_id=u and day=d
      and origin in ('fill','auto','check') and light is not null)
      and not exists(select from assignments where user_id=u and day=d and light is null
        and origin is distinct from 'extra') then return; end if;
  wanted:=case when extra then 1
    when missing=0 and not exists(select from assignments where user_id=u and day=d and origin is distinct from 'check')
      then greatest(0,lim-n)
    else least(missing,greatest(0,lim-n)) end;
  kind:=case when extra then 'extra' when missing>0 then 'fill' else 'auto' end;
  -- If no distinct replacement is possible and the whole day would be empty,
  -- fall back to the regular future-only day policy.
  if kind='fill' and n=0 and not exists(
    select from targets t join active_targets(u) v on v.id=t.id
    where t.user_id=u and t.next_review>d and not exists(
      select from assignments p where p.target_id=t.id and p.version=t.version
        and p.original_due=d and p.origin='extra' and p.completed_at is not null)
  ) then kind:='auto'; wanted:=lim; end if;
  for candidate in
    select t as target,t.*,v.rank_weight from targets t join active_targets(u) v on v.id=t.id
    where t.user_id=u and not exists(select from assignments x where x.day=d and x.target_id=t.id)
      and (extra or t.next_review>d)
      -- A replacement must not be the very source whose advance removed it.
      and (kind<>'fill' or not exists(
        select from assignments prior where prior.user_id=u and prior.target_id=t.id
          and prior.version=t.version and prior.original_due=d and prior.origin='extra'
          and prior.completed_at is not null))
    order by t.next_review,v.rank_weight desc,t.id limit wanted
  loop
    select * into c from public.cards where user_id=u and coalesce(source_id,id)=candidate.id
      and study_archived_at is null order by id limit 1;
    if not found then continue; end if;
    parts:=ranked_layout(c,candidate.target,candidate.rank_weight);
    insert into assignments(user_id,target_id,day,card_id,version,position,title,category,card_type,rank,layout,answer,origin,original_due)
      values(u,candidate.id,d,c.id,candidate.version,coalesce((select max(position)+1 from assignments where user_id=u and day=d),1),
      coalesce(c.title,''),coalesce(c.category,'その他'),c.card_type,(array['C','B','B+','A','A+'])[candidate.rank_weight],
      parts,coalesce(c.answer,''),kind,candidate.next_review);
    if extra then return; end if;
  end loop;
  if extra then return; end if;
  for a in select * from assignments where user_id=u and day=d and origin is distinct from 'extra' and light is null loop
    select * into old from assignments where target_id=a.target_id and day=d-1 and version=a.version
      and completed_at is null and grades<>'{}';
    if found and a.grades='{}' and old.card_id is not null and exists(select from public.cards where id=old.card_id and user_id=u and study_archived_at is null) then
      select coalesce(jsonb_object_agg(key,value),'{}') into carry from jsonb_each(old.grades) where value<>'0';
      update assignments set layout=old.layout,card_id=old.card_id,answer=old.answer,grades=carry,carried=carry
        where target_id=a.target_id and day=d;
    end if;
  end loop;
  if exists(select from assignments where user_id=u and day=d and light is null and origin is distinct from 'extra')
    or (select sum(cardinality(light)) is distinct from least(10,
      (sum(cardinality(questions(layout))-coalesce((select count(*) from jsonb_object_keys(carried)),0))+1)::bigint/2)
      from assignments where user_id=u and day=d and origin is distinct from 'extra') then
    with scored as (
      select x.target_id,h,
        (rank_weight(x.rank)-1)*10 + case prev.g when 0 then 30 when 2 then 15 when 3 then 15 else 0 end
        + greatest(0,d-t.next_review)*(2+coalesce(case when exists(select from assignments y where y.target_id=t.id and y.version=t.version and y.completed_at is not null and y.day<d) then 6.0/nullif(t.interval,0) end,0)) score,
        prev.day,x.position
      from assignments x join targets t on t.id=x.target_id
      cross join lateral unnest(questions(x.layout)) h
      left join lateral (select y.day,(y.grades->>h::text)::int g from assignments y
        where y.target_id=x.target_id and y.version=x.version and y.day<d and y.grades?h::text
        order by y.day desc limit 1) prev on true
      where x.user_id=u and x.day=d and x.origin is distinct from 'extra' and not (coalesce(x.carried,'{}')?h::text)
    ), picked as (select * from scored order by score desc,day nulls first,position,h
      limit (select least(10,(count(*)+1)/2) from scored))
    update assignments x set light=array(select p.h from picked p where p.target_id=x.target_id order by p.score desc,p.h)
      where x.user_id=u and x.day=d and x.origin is distinct from 'extra';
  end if;
end $$;

create function study_private.habit_summary(u uuid) returns jsonb
language plpgsql set search_path=study_private,pg_temp as $$
declare d date:=today(); goal_count int; credit int; left_count int; light_left int; total_count int;
begin
  with items as (
    select a.*,h from assignments a cross join lateral unnest(questions(a.layout)) h
    where a.user_id=u and a.day=d and a.origin is distinct from 'extra' and not (coalesce(a.carried,'{}')?h::text)
  )
  select count(*),count(*) filter(where h=any(light)),
    count(*) filter(where not grades?h::text), count(*) filter(where h=any(light) and not grades?h::text),
    (select count(*) from (
      select target_id,version,h from items where grades?h::text
      union select target_id,version,hole from practice_answers where user_id=u and day=d
    ) distinct_answers)
  into total_count,goal_count,left_count,light_left,credit from items;
  insert into habit_days(user_id,day,goal,done,remaining,full_done)
    values(u,d,goal_count,credit,left_count,total_count>0 and left_count=0)
    on conflict(user_id,day) do update set goal=excluded.goal,done=excluded.done,
      remaining=excluded.remaining,full_done=excluded.full_done;
  return jsonb_build_object('goal',goal_count,'done',credit,'left',left_count,'lightLeft',light_left,
    'questions',total_count,'achieved',credit>=goal_count and goal_count>0);
end $$;

create function study_private.habit_review(u uuid,mode text) returns jsonb
language plpgsql set search_path=study_private,pg_temp as $$
declare d date:=today(); s jsonb; result jsonb; cur assignments;
begin
  perform plan_habits(u);
  s:=habit_summary(u);
  if mode='extra' then
    if (s->>'left')::int<>0 or (s->>'goal')::int=0 then raise exception 'unfinished' using errcode='40001'; end if;
    if not exists(select from assignments where day=d and user_id=u and origin='extra' and completed_at is null)
      then perform plan_habits(u,true); end if;
  end if;
  select * into cur from assignments x where user_id=u and day=d and completed_at is null
    and (coalesce(origin,'due')='extra')=(mode='extra')
    and (mode<>'light' or exists(select from unnest(x.light) h where not x.grades?h::text))
    order by position limit 1;
  select jsonb_build_object('day',d,'total',count(*),'completed',count(completed_at),
    'current',case when cur.target_id is not null then to_jsonb(cur) end,
    'next_review',(array_agg(next_review order by completed_at desc nulls last))[1],
    'days',(select jsonb_agg(jsonb_build_object('day',day,'goal',goal,'done',done,'full_done',full_done) order by day) from habit_days where user_id=u),
    'holes',0,'remaining',s->'left','habit',s,'unassigned',0,
    'retry_count',(select count(*) from retry_items(u)),
    'reviewed_sources',coalesce((select jsonb_agg(jsonb_build_object('id',src.id,'title',src.title))
      from public.source_cards src join assignments x on x.target_id=src.id
      where x.user_id=u and x.day=d and x.completed_at is not null),'[]'),
    'extraCount',(select count(*) from assignments where day=d and user_id=u and origin='extra' and completed_at is not null))
  into result from assignments where day=d and user_id=u and origin is distinct from 'extra';
  return result;
end $$;

-- Keep existing conflict checks, grading rules and idempotent retries.

create or replace function study_private.evaluate(p_user uuid,p_data jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
  a study_private.assignments%rowtype;
  t study_private.targets%rowtype;
  changes jsonb := p_data->'grades';
  all_grades jsonb;
  hole_ids integer[];
  valid_keys text[];
  quality integer;
  next_interval integer;
  normal_interval integer;
  next_repetitions integer;
  next_ease double precision;
  covered integer[];
  complete boolean := coalesce((p_data->>'finish')::boolean,false);
begin
  select d.* into a from study_private.assignments d where d.user_id=p_user
    and d.target_id=(p_data->>'target_id')::uuid and d.day=(p_data->>'day')::date;
  if not found or a.version is distinct from (p_data->>'version')::uuid
    or a.card_id is distinct from (p_data->>'card_id')::uuid then
    raise exception 'assignment changed' using errcode='40001';
  end if;
  if a.completed_at is not null then
    if jsonb_typeof(changes)='object' and changes<>'{}'::jsonb and a.grades @> changes then
      return to_jsonb(a);
    end if;
    raise exception 'review already completed with different grades' using errcode='40001';
  end if;
  if a.day<>study_private.today() then raise exception 'day changed' using errcode='40001'; end if;
  select t0.* into t from study_private.targets t0 where t0.id=a.target_id and t0.user_id=p_user for update;
  if t.version is distinct from a.version then raise exception 'card changed' using errcode='40001'; end if;
  hole_ids := study_private.holes(a.layout);
  valid_keys := case when cardinality(hole_ids)=0 then array['0'] else hole_ids::text[] end;
  if jsonb_typeof(changes) is distinct from 'object' or changes='{}'::jsonb or exists (
    select 1 from jsonb_each(changes) g where g.key<>all(valid_keys)
      or not (g.value <@ case when cardinality(hole_ids)=0
        then '[0,3,4,5]'::jsonb else '[0,2,4]'::jsonb end and jsonb_typeof(g.value)='number')
  ) then raise exception 'invalid grades' using errcode='22023'; end if;

  if a.revision is distinct from (p_data->>'revision')::integer then
    if not complete and a.grades @> changes then return to_jsonb(a); end if;
    raise exception 'draft changed' using errcode='40001';
  end if;
  all_grades := a.grades || changes;
  if complete then
    if not (all_grades ?& valid_keys) then raise exception 'missing grades' using errcode='22023'; end if;
    select min(value::integer) into quality from jsonb_each(all_grades);
    normal_interval := case t.repetitions when 0 then 1 when 1 then 6
      else greatest(1,floor(least(t.interval*t.ease_factor,36500))::integer) end;
    next_repetitions := t.repetitions+1;
    next_interval := normal_interval;
    if quality=0 then
      next_interval := 1;
      next_repetitions := 0;
    elsif quality=2 then
      next_interval := least(normal_interval,greatest(1,t.interval/2));
      next_repetitions := t.repetitions;
    end if;
    select coalesce(array_agg(distinct h order by h),'{}') into covered from unnest(t.seen_holes || hole_ids) h;
    if quality=4 and cardinality(hole_ids)>0 and exists (
      select 1 from study_private.active_targets(p_user) active where active.id=t.id and not (covered @> active.holes)
    ) then next_interval := least(next_interval,6); end if;
    next_ease := greatest(1.3,t.ease_factor+0.1-(5-quality)*(0.08+(5-quality)*0.02));
    if a.origin in ('check','auto','fill') then
      next_interval:=t.next_review-a.day;
    else
      update study_private.targets set next_review=a.day+next_interval, interval=next_interval,
      ease_factor=next_ease, repetitions=next_repetitions, seen_holes=covered where id=t.id;
    end if;
  end if;
  update study_private.assignments d set grades=all_grades, revision=d.revision+1,
    completed_at=case when complete then now() else null end,
    next_review=case when complete then a.day+next_interval else null end
    where d.target_id=a.target_id and d.day=a.day returning d.* into a;
  return to_jsonb(a);
end;
$$;

-- Each authenticated operation derives the owner from the existing invitation.
create or replace function public.study_api(p_action text,p_payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path=study_private,pg_temp as $$
declare u uuid:=scope_owner(); d date:=today(); result jsonb; target_key uuid; v uuid; h int; g int; sub jsonb;
begin
  perform pg_advisory_xact_lock(hashtextextended(u::text,739));
  if p_action='review_view' and p_payload?'mode' then
    return habit_review(u,p_payload->>'mode');
  elsif p_action='practice_grade' then
    target_key:=(p_payload->>'id')::uuid; v:=(p_payload->>'version')::uuid;
    h:=(p_payload->>'hole')::int; g:=(p_payload->>'grade')::int;
    if (p_payload->>'day')::date is distinct from d or g not in (0,2,3,4,5)
      or not exists(select from targets t join public.cards c on coalesce(c.source_id,c.id)=t.id
        where t.id=target_key and t.user_id=u and t.version=v and c.user_id=u and c.study_archived_at is null
        and h=any(questions(full_layout(c)))) then raise exception 'changed' using errcode='40001'; end if;
    perform plan_habits(u);
    insert into practice_answers values(u,d,target_key,v,h,g)
      on conflict(user_id,day,target_id,version,hole) do update set grade=excluded.grade;
    return habit_summary(u);
  elsif p_action='reminders' then
    if p_payload?'email' then
      insert into reminders values(u,(p_payload->>'email')::time,(p_payload->>'push')::time)
        on conflict(user_id) do update set email=excluded.email,push=excluded.push;
    end if;
    sub:=p_payload->'subscription';
    if sub is not null then
      if (sub->>'endpoint') !~ '^https://([A-Za-z0-9-]+\.)*(push\.apple\.com|notify\.windows\.com|push\.services\.mozilla\.com|fcm\.googleapis\.com)/' then
        raise exception 'unsupported endpoint' using errcode='22023'; end if;
      insert into devices values(sub->>'endpoint',u,sub)
        on conflict(endpoint) do update set subscription=excluded.subscription where devices.user_id=u;
      if not found then raise exception 'subscription changed' using errcode='40001'; end if;
    end if;
    delete from devices where user_id=u and endpoint=p_payload->>'remove';
    return coalesce((select to_jsonb(r)-'user_id' from reminders r where user_id=u),'{}');
  elsif p_action='bulk_metadata' then return bulk_metadata(p_payload);
  end if;
  if p_action='practice_page' then perform seed_targets(u); end if;
  result:=dispatch_experience(p_action,p_payload);
  if p_action='evaluate' then
    if exists(select from habit_days where user_id=u and day=d) then
      result:=result||jsonb_build_object('habit',habit_summary(u));
    end if;
  elsif p_action='practice_page' then
    result:=result||jsonb_build_object('day',d);
  elsif p_action='backup' then
    -- Preserve the exact shape of assignments restored from legacy 3.0.
    result:=jsonb_set(result,'{assignments}',coalesce((select jsonb_agg(
      case when value->>'origin' is null and value->>'light' is null
        then value-'origin'-'original_due'-'carried'-'light' else value end order by i)
      from jsonb_array_elements(result->'assignments') with ordinality p(value,i)),'[]'));
    if exists(select from habit_days where user_id=u) then
      result:=result||jsonb_build_object('habit_days',(select jsonb_agg(to_jsonb(x)-'user_id' order by day) from habit_days x where user_id=u),
        'practice_answers',coalesce((select jsonb_agg(to_jsonb(x)-'user_id' order by day,target_id,version,hole) from practice_answers x where user_id=u),'[]'));
    end if;
  elsif p_action='restore' then
    insert into habit_days select (jsonb_populate_record(null::habit_days,value||jsonb_build_object('user_id',u))).*
      from jsonb_array_elements(p_payload->'habit_days') on conflict do nothing;
    insert into practice_answers select (jsonb_populate_record(null::practice_answers,value||jsonb_build_object('user_id',u))).*
      from jsonb_array_elements(p_payload->'practice_answers') on conflict do nothing;
  elsif p_action='stats_view' then
    result:=result||jsonb_build_object('today',d,'days',coalesce((select jsonb_agg(to_jsonb(x)-'user_id' order by x.day)
      from habit_days x where user_id=u),'[]'),'past',coalesce((select jsonb_agg(distinct day) from assignments
      where user_id=u and grades<>'{}' and day<coalesce((select min(day) from habit_days where user_id=u),d)),'[]'));
  end if;
  return result;
end $$;
revoke execute on function public.study_api(text,jsonb),study_private.plan_habits(uuid,boolean),
  study_private.habit_summary(uuid),study_private.habit_review(uuid,text),study_private.questions(jsonb)
  from public,anon,authenticated;
grant execute on function public.study_api(text,jsonb) to authenticated;

-- Server only. The daily snapshot is independent of notification consent.
create function public.habit_tick() returns void language plpgsql security definer
set search_path=study_private,pg_temp as $$
declare d date:=today();
begin
  insert into habit_days(user_id,day,goal,overdue)
    select i.user_id,d,case when count(c.id)>0 then 1 else 0 end,
      count(distinct t.id) filter(where t.next_review<d)
    from identities i join auth.users a on a.id=i.auth_id
    join invitations v on v.email=lower(btrim(a.email))
    left join public.cards c on c.user_id=i.user_id and c.study_archived_at is null
    left join targets t on t.user_id=i.user_id and t.id=coalesce(c.source_id,c.id)
    group by i.user_id
  on conflict(user_id,day) do update set overdue=excluded.overdue,
    goal=case when habit_days.remaining=0 and not habit_days.full_done and habit_days.done=0
      then excluded.goal else habit_days.goal end;
end $$;

create function public.habit_delivery(channel_in text, claim uuid default null, outcome text default null)
returns jsonb language plpgsql security definer set search_path=study_private,pg_temp as $$
declare stamp timestamp:=now() at time zone 'Asia/Tokyo'; d date:=today(); bundle jsonb;
begin
  if outcome is not null then
    if outcome not in ('sent','unknown','expired','failed') then raise exception 'invalid result'; end if;
    with updated as (
      update deliveries set status=outcome where token=claim and channel=channel_in and status='sending'
        returning destination,user_id
    ) delete from devices x using updated y where outcome='expired' and x.user_id=y.user_id and x.endpoint=y.destination;
    return '[]';
  end if;
  if channel_in not in ('push','email') then raise exception 'invalid channel'; end if;
  with eligible as (
    select r.user_id,a.email,dev.subscription,coalesce(dev.endpoint,'mail') dest,h.remaining,
      coalesce(h.goal>0 and h.done>=h.goal,false) achieved
    from reminders r join identities i on i.user_id=r.user_id
    join auth.users a on a.id=i.auth_id join invitations v on v.email=lower(btrim(a.email))
    left join devices dev on dev.user_id=r.user_id and channel_in='push'
    left join habit_days h on h.user_id=r.user_id and h.day=d
    where (channel_in='email' or dev.endpoint is not null)
      and stamp-(d+case when channel_in='push' then r.push else r.email end)
        between interval '0' and interval '30 minutes'
      and not coalesce(h.full_done,false)
      and exists(select from public.cards c where c.user_id=r.user_id and c.study_archived_at is null)
      and not exists(select from assignments x where x.user_id=r.user_id and x.day=d
        and x.origin is distinct from 'extra' group by x.user_id having bool_and(x.completed_at is not null))
  ), queued as (
    insert into deliveries(user_id,day,channel,destination)
      select user_id,d,channel_in,dest from eligible where claim is null
      on conflict do nothing returning token
  ), locked as (
    update deliveries z set status='sending' from eligible e
    where z.user_id=e.user_id and z.day=d and z.channel=channel_in and z.destination=e.dest
      and z.status='pending' and z.token=claim
    returning z.token,e.achieved,e.remaining,e.subscription,case when channel_in='email' then e.email end email
  )
  select case when claim is null then
    coalesce((select jsonb_agg(token) from (
      select token from queued union select z.token from deliveries z join eligible e
        on z.user_id=e.user_id and z.destination=e.dest where z.day=d and z.channel=channel_in and z.status='pending'
    ) q),'[]')
    else coalesce((select jsonb_agg(to_jsonb(l)) from locked l),'[]') end into bundle;
  return bundle;
end $$;
revoke all on function public.habit_tick(),public.habit_delivery(text,uuid,text) from public,anon,authenticated;
grant execute on function public.habit_tick(),public.habit_delivery(text,uuid,text) to service_role;
