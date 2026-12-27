-- Install after successful bootstrap. No HTTP requests without a registered, opted-in device.
select cron.schedule('habit-day-snapshot','5 15 * * *','select public.habit_tick()');
select cron.schedule('habit-reminders-minute','*/5 * * * *',$job$
  select study_private.invoke_push(false)
  where exists(select from study_private.reminders r join study_private.devices d using(user_id)
    where (now() at time zone 'Asia/Tokyo') - (study_private.today()+r.push)
      between interval '0' and interval '30 minutes');
$job$);
