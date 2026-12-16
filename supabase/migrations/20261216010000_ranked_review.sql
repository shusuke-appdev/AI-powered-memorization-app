-- Resolve the candidate layout once per new assignment. Never edit stored variants.
create function study_private.full_layout(c public.cards) returns jsonb
language plpgsql stable set search_path = ''
as $$
declare
  base jsonb := study_private.assignment_layout(c);
  src text;
  token text;
  pos integer := 0;
  slot integer := 0;
  result jsonb := '[]';
  part jsonb;
  original text;
begin
  if c.source_id is null or c.study_layout is null or cardinality(study_private.holes(base))=0 then
    return base;
  end if;
  select source_text into src from public.source_cards
    where user_id=c.user_id and id=c.source_id and study_archived_at is null;
  if src is null or src !~ '^(【[^【】]+】|[^【】])+$' then return base; end if;
  -- Generated variants retain one segment per token, including visible answers.
  for token in select m[1] from regexp_matches(src,'【[^【】]+】|[^【】]+','g') m loop
    part := base->pos;
    if part is null then return base; end if;
    if left(token,1)='【' then
      slot := slot+1;
      original := substr(token,2,length(token)-2);
      if jsonb_typeof(part)='object' then
        if (part->>'hole')::int is distinct from slot then return base; end if;
      elsif part=to_jsonb(original) then
        part := jsonb_build_object('hole',slot,'answer',original);
      end if;
    elsif jsonb_typeof(part)<>'string' then return base;
    end if;
    result := result || jsonb_build_array(part);
    pos := pos+1;
  end loop;
  if pos<>jsonb_array_length(base) then return base; end if;
  return result;
end;
$$;

create function study_private.ranked_layout(c public.cards, t study_private.targets, weight integer)
returns jsonb language sql stable set search_path = ''
as $$
  with layout as materialized (select study_private.full_layout(c) as parts),
  history as materialized (
    select d.day,d.grades from study_private.assignments d
    where d.user_id=t.user_id and d.target_id=t.id and d.version=t.version and d.completed_at is not null
  ), latest as (
    select distinct on (g.key) g.key,g.value::int as grade,h.day
    from history h cross join lateral jsonb_each_text(h.grades) g order by g.key,h.day desc
  ), candidates as (
    select id,l.day,case when l.grade in (0,2) then 0
      when l.day is null and id<>all(t.seen_holes) then 1 else 2 end as bucket
    from layout cross join lateral unnest(study_private.holes(parts)) id
    left join latest l on l.key=id::text
  ), priority as (
    select id,bucket,row_number() over(partition by bucket order by day nulls first,id) as turn
    from candidates
  ), picked as (
    select id from priority
    order by bucket=2,turn, (bucket + (select count(*) from history where (select count(*) from jsonb_object_keys(grades))%2=1))%2,id
    limit (select (count(*)*weight+4)/5 from candidates)
  )
  select coalesce(jsonb_agg(case when jsonb_typeof(part)='object' and
    (part->>'hole')::int not in (select id from picked) then part->'answer' else part end order by n),'[]')
  from layout cross join lateral jsonb_array_elements(parts) with ordinality x(part,n)
$$;

create or replace function study_private.daily(p_user uuid) returns jsonb
language plpgsql set search_path = ''
as $$
declare
  today date := study_private.today();
  quota integer := coalesce((select u.daily_quota from public.users u where u.id=p_user),15);
  remaining integer;
  start_position integer;
  candidate record;
  chosen public.cards%rowtype;
  assigned jsonb;
begin
  perform study_private.seed_targets(p_user);
  delete from study_private.assignments d
  where d.user_id=p_user and d.day=today and d.completed_at is null and not exists (
    select 1 from public.cards c join study_private.targets t on t.id=d.target_id
    where c.user_id=p_user and c.id=d.card_id and c.study_archived_at is null and t.version=d.version
  );

  -- Preserve confirmed work and the active draft when the quota is reduced.
  delete from study_private.assignments d where d.user_id=p_user and d.day=today and d.target_id in (
    select pending.target_id from study_private.assignments pending
    where pending.user_id=p_user and pending.day=today and pending.completed_at is null
      and pending.grades='{}'::jsonb
    order by pending.position
    offset greatest(quota - (select count(*) from study_private.assignments kept
      where kept.user_id=p_user and kept.day=today and (kept.completed_at is not null or kept.grades<>'{}'::jsonb)),0)
  );

  select greatest(quota-count(*),0),coalesce(max(d.position)+1,0)
    into remaining,start_position from study_private.assignments d where d.user_id=p_user and d.day=today;
  for candidate in
    select t as target,t.*,active.rank_weight from study_private.targets t
    join study_private.active_targets(p_user) active on active.id=t.id
    where t.user_id=p_user and t.next_review<=today and not exists (
      select 1 from study_private.assignments d where d.target_id=t.id and d.day=today
    )
    order by case when t.next_review <= today-7 then t.next_review end asc nulls last,
      active.rank_weight desc,t.next_review,t.ease_factor,t.id
    limit remaining
  loop
    select c.* into chosen from public.cards c
    where c.user_id=p_user and coalesce(c.source_id,c.id)=candidate.id and c.study_archived_at is null
    order by (
      select count(*) from unnest(study_private.holes(study_private.assignment_layout(c))) h
      where h <> all(candidate.seen_holes)
    ) desc,
    (select max(d.day) from study_private.assignments d
      where d.card_id=c.id and d.user_id=p_user and d.completed_at is not null) asc nulls first,
    c.id limit 1;
    assigned := study_private.ranked_layout(chosen,candidate.target,candidate.rank_weight);
    insert into study_private.assignments(
      user_id,target_id,day,card_id,version,position,title,category,card_type,rank,layout,answer
    ) values (
      p_user,candidate.id,today,chosen.id,candidate.version,start_position,coalesce(chosen.title,''),
      coalesce(chosen.category,'その他'),chosen.card_type,
      (array['C','B','B+','A','A+'])[candidate.rank_weight],
      assigned,case when chosen.card_type in ('知識','類型') then ''
        else coalesce((select string_agg(part->>'answer',' / ' order by n)
          from jsonb_array_elements(assigned) with ordinality x(part,n)),chosen.answer) end
    );
    start_position := start_position+1;
  end loop;
  return jsonb_build_object(
    'day',today,
    'assignments',coalesce((select jsonb_agg(to_jsonb(d) order by d.position)
      from study_private.assignments d where d.user_id=p_user and d.day=today),'[]'),
    'unassigned',(select count(*) from study_private.targets t join study_private.active_targets(p_user) active on active.id=t.id
      where t.user_id=p_user and t.next_review<=today and not exists (
        select 1 from study_private.assignments d where d.target_id=t.id and d.day=today
      ))
  );
end;
$$;

create or replace function study_private.manage_list(p_owner uuid, f jsonb) returns jsonb
language sql stable set search_path = ''
as $$
  with candidates as (
    select s.id,s.study_version,true as source,s.title,s.category,s.card_type,s.study_tags,
      left(s.source_text,40) as caption,
      (select count(*) from public.cards c where c.user_id=s.user_id and c.source_id=s.id and c.study_archived_at is null) as card_count,
      coalesce((select max(study_private.rank_weight(c.rank)) from public.cards c where c.user_id=s.user_id
        and c.source_id=s.id and c.study_archived_at is null),2) as rank_weight,
      s.study_favorite or exists(select 1 from public.cards c where c.user_id=s.user_id and c.source_id=s.id
        and c.study_archived_at is null and c.is_favorite) as favorite
    from public.source_cards s where s.user_id=p_owner and s.study_archived_at is null
      and (coalesce(btrim(f->>'query'),'')='' or exists(select 1 from unnest(array[s.title,s.source_text]||s.study_tags) value
        where strpos(lower(value),lower(btrim(f->>'query')))>0)
        or exists(select 1 from public.cards c where c.user_id=s.user_id and c.source_id=s.id and c.study_archived_at is null
          and (strpos(lower(c.question),lower(btrim(f->>'query')))>0 or strpos(lower(c.answer),lower(btrim(f->>'query')))>0)))
    union all
    select c.id,c.study_version,false,c.title,c.category,c.card_type,c.study_tags,left(c.question,40),1,
      study_private.rank_weight(c.rank),coalesce(c.is_favorite,false)
    from public.cards c where c.user_id=p_owner and c.source_id is null and c.study_archived_at is null
      and (coalesce(btrim(f->>'query'),'')='' or exists(select 1 from unnest(array[c.title,c.question,c.answer]||c.study_tags) value
        where strpos(lower(value),lower(btrim(f->>'query')))>0))
  ), filtered as (
    select c.*,t.next_review,(array['C','B','B+','A','A+'])[c.rank_weight] as rank
    from candidates c left join study_private.targets t on t.id=c.id and t.user_id=p_owner
    where (coalesce(f->>'subject','')='' or coalesce(c.category,'その他')=f->>'subject')
      and (coalesce(f->>'rank','')='' or c.rank_weight=study_private.rank_weight(f->>'rank'))
      and (coalesce(f->>'type','')='' or c.card_type=f->>'type')
  ), paged as (
    select * from filtered order by
      case when f->>'sort'='rank' then rank_weight end desc,
      case when f->>'sort'='favorite' then favorite end desc,
      case when f->>'sort'='due' then next_review end asc nulls last,
      coalesce(nullif(title,''),caption),id
    offset greatest(coalesce((f->>'offset')::int,0),0) limit 20
  )
  select jsonb_build_object('total',(select count(*) from filtered),
    'archives',(select count(*) from study_private.archives_for(p_owner)),
    'items',coalesce((select jsonb_agg(to_jsonb(p)) from paged p),'[]'::jsonb))
$$;

create function study_private.bulk_metadata(payload jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  owner_id uuid := study_private.scope_owner();
  request_key uuid := (payload->>'request_id')::uuid;
  saved study_private.mutation_receipts%rowtype;
  item record;
  new_rank text := nullif(payload->>'rank','');
  additions text[] := array(select btrim(value) from jsonb_array_elements_text(payload->'add'));
  removals text[] := array(select btrim(value) from jsonb_array_elements_text(payload->'remove'));
  changed integer := 0;
begin
  if request_key is null or jsonb_typeof(payload->'items') is distinct from 'array'
     or jsonb_array_length(payload->'items') not between 1 and 20
     or new_rank not in ('C','B','B+','A','A+') or additions && removals
     or exists(select 1 from unnest(additions||removals) tag where tag is null or tag='')
     or (new_rank is null and cardinality(additions||removals)=0) then
    raise exception 'invalid bulk edit' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(owner_id::text,739));
  select * into saved from study_private.mutation_receipts r
    where r.user_id=owner_id and r.operation='bulk_metadata' and r.request_id=request_key;
  if found then
    if saved.fingerprint<>md5(payload::text) then raise exception 'request changed' using errcode='40001'; end if;
    return saved.response;
  end if;
  for item in select * from jsonb_to_recordset(payload->'items') i(id uuid,source boolean,study_version uuid) loop
    if item.source then
      update public.source_cards s set study_version=gen_random_uuid(),
        study_tags=case when cardinality(additions||removals)=0 then s.study_tags
          else array(select tag from unnest(s.study_tags||additions) with ordinality u(tag,n)
            where tag<>all(removals) group by tag order by min(n)) end
      where s.id=item.id and s.user_id=owner_id and s.study_version=item.study_version and s.study_archived_at is null;
      if not found then raise exception 'source changed' using errcode='40001'; end if;
      if new_rank is not null then
        update public.cards set rank=new_rank where user_id=owner_id and source_id=item.id and study_archived_at is null;
        if not found then raise exception 'no active cards' using errcode='22023'; end if;
      end if;
    else
      update public.cards c set rank=coalesce(new_rank,c.rank),study_version=gen_random_uuid(),
        study_tags=case when cardinality(additions||removals)=0 then c.study_tags
          else array(select tag from unnest(c.study_tags||additions) with ordinality u(tag,n)
            where tag<>all(removals) group by tag order by min(n)) end
      where c.id=item.id and c.user_id=owner_id and c.source_id is null and c.study_version=item.study_version
        and c.study_archived_at is null;
      if not found then raise exception 'card changed' using errcode='40001'; end if;
    end if;
    changed:=changed+1;
  end loop;
  delete from study_private.mutation_receipts where user_id=owner_id and created_at<now()-interval '30 days';
  insert into study_private.mutation_receipts(user_id,operation,request_id,fingerprint,response)
    values(owner_id,'bulk_metadata',request_key,md5(payload::text),to_jsonb(changed));
  return to_jsonb(changed);
end;
$$;

revoke execute on function study_private.full_layout(public.cards),
  study_private.ranked_layout(public.cards,study_private.targets,integer),
  study_private.bulk_metadata(jsonb) from public, anon, authenticated;
grant execute on function study_private.bulk_metadata(jsonb) to authenticated;

create or replace function public.study_api(p_action text,p_payload jsonb default '{}') returns jsonb
language sql security invoker set search_path = ''
as $$ select case when p_action='bulk_metadata' then study_private.bulk_metadata(p_payload)
  else study_private.dispatch_experience(p_action,p_payload) end $$;
