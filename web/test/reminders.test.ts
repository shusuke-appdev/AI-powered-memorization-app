import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';

const script=readFileSync(new URL('../../tools/habits/Reminder.gs',import.meta.url),'utf8');
test('mail worker is off by default, rechecks each ticket, and avoids uncertain retries',()=>{
  const calls:string[]=[];
  const sent:{to:string;body:string}[]=[];
  let enabled=false,quota=0;
  const config:Record<string,string>={FUNCTION_URL:'https://example.test',APP_ORIGIN:'https://study.test',MAIL_SECRET:'fixture'};
  const context={
    PropertiesService:{getScriptProperties:()=>({getProperty:(key:string)=>key==='SEND'&&enabled?'enabled':config[key]})},
    MailApp:{getRemainingDailyQuota:()=>quota,sendEmail:(msg:{to:string;body:string})=>{sent.push(msg);throw Error('unknown');}},
    UrlFetchApp:{fetch:(_url:string,opts:{payload:string})=>{
      const {token,outcome}=JSON.parse(opts.payload);
      calls.push(outcome||token||'queue');
      return {getResponseCode:()=>200,getContentText:()=>JSON.stringify(!token?['completed','active']:
        outcome||token==='completed'?null:{recipient:'learner@example.test',text:'復習'})};
    }}
  };
  const tick=()=>runInNewContext(script+'\nsendHabitReminders()',context);
  tick();assert.equal(calls.length,0);
  enabled=true;tick();assert.deepEqual(calls,['queue']);
  quota=1;tick();assert.deepEqual(calls,['queue','queue','completed','active','unknown']);
  assert.equal(sent.length,1);
  assert.equal(sent[0].to,'learner@example.test');
  assert.match(sent[0].body,/review\?settings=1/);
});
