// Install one five-minute trigger under the dedicated Gmail account.
function sendHabitReminders() {
  const config = PropertiesService.getScriptProperties();
  if (config.getProperty('SEND') !== 'enabled') return;
  const endpoint = config.getProperty('FUNCTION_URL');
  const app = config.getProperty('APP_ORIGIN');
  const key = config.getProperty('MAIL_SECRET');
  if (!endpoint || !key || !app || !endpoint.startsWith('https://') || !app.startsWith('https://')) throw Error('Check reminder configuration');
  function invoke(data) {
    const result = UrlFetchApp.fetch(endpoint, {
      method:'post', contentType:'application/json', headers:{'x-habit-key':key},
      payload:JSON.stringify(data),followRedirects:false,muteHttpExceptions:true
    });
    if(result.getResponseCode()!==200) throw Error('Reminder service unavailable');
    return JSON.parse(result.getContentText());
  }
  for(const token of invoke({})) {
    if(MailApp.getRemainingDailyQuota()<1) break;
    const job=invoke({token});
    if(!job)continue;
    let outcome='unknown';
    try{
      MailApp.sendEmail({
        to:job.recipient,name:'暗記カード',subject:'今日の復習のお知らせ',
        body:job.text+'\n\n復習を開く\n'+app+'/review\n\n通知の変更・停止\n'+app+'/review?settings=1'
      });
      outcome='sent';
    } catch(error) { /* Do not log the address or retry uncertain sends. */ }
    invoke({token,outcome});
  }
}
