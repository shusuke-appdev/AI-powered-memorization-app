-- Supabase only. Apply separately from the portable study migrations.
create extension if not exists pg_cron;
create extension if not exists pg_net;
-- Shared queue receives only one-use triggers, never stored keys.
create table if not exists study_private.habit_triggers(digest bytea primary key, expires timestamptz not null);
revoke all on study_private.habit_triggers from public,anon,authenticated;

create or replace function public.habit_push_config(candidate text, initial_keys jsonb default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare keys jsonb;
begin
  delete from study_private.habit_triggers where digest=sha256(convert_to(candidate,'UTF8')) and expires>now();
  if not found then return null; end if;
  perform pg_advisory_xact_lock(739,88);
  select decrypted_secret::jsonb into keys from vault.decrypted_secrets where name='habit_vapid';
  if keys is null and initial_keys is not null then
    perform vault.create_secret(initial_keys::text,'habit_vapid');
    keys:=initial_keys;
  end if;
  return coalesce(keys,'{}'::jsonb);
end $$;
revoke all on function public.habit_push_config(text,jsonb) from public,anon,authenticated;
grant execute on function public.habit_push_config(text,jsonb) to service_role;

create or replace function study_private.invoke_push(bootstrap boolean default false)
returns bigint language plpgsql security definer set search_path='' as $$
declare ticket text:=encode(extensions.gen_random_bytes(32),'hex');
begin
  delete from study_private.habit_triggers where expires<=now();
  insert into study_private.habit_triggers values(sha256(convert_to(ticket,'UTF8')),now()+interval '90 seconds');
  return net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name='habit_function_url'),
    headers := jsonb_build_object('Content-Type','application/json',
      'x-habit-key',ticket),
    body := jsonb_build_object('bootstrap',bootstrap), timeout_milliseconds := 25000
  );
end $$;
revoke all on function study_private.invoke_push(boolean) from public,anon,authenticated;
