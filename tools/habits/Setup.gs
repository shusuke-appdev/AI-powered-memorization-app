function prepareReminders() {
  const props = PropertiesService.getScriptProperties();
  const owner = 'REPLACE_WITH_SENDER';
  if (Session.getEffectiveUser().getEmail().toLowerCase() !== owner) throw Error('通知専用アカウントで実行してください');
  const endpoint = 'REPLACE_WITH_FUNCTION_URL';
  const app = 'REPLACE_WITH_APP_ORIGIN';
  if (props.getProperty('FUNCTION_URL') && props.getProperty('FUNCTION_URL') !== endpoint) throw Error('別のプロジェクトです');
  const secret = props.getProperty('MAIL_SECRET') || 'mail-' + Utilities.getUuid() + Utilities.getUuid();
  props.setProperties({FUNCTION_URL:endpoint, APP_ORIGIN:app, MAIL_SECRET:secret});
  const digest = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, secret);
  console.log('照合用ID ' + digest.map(b => ('0'+(b & 255).toString(16)).slice(-2)).join(''));
}
function enableReminders() {
  const lock = LockService.getScriptLock();
  lock.waitLock(5000);
  try {
    prepareReminders();
    const props = PropertiesService.getScriptProperties();
    const response = UrlFetchApp.fetch(props.getProperty('FUNCTION_URL'),{
      method:'post',contentType:'application/json',headers:{'x-habit-key':props.getProperty('MAIL_SECRET')},
      payload:JSON.stringify({check:true}),followRedirects:false,muteHttpExceptions:true
    });
    if(response.getResponseCode()!==200 || JSON.parse(response.getContentText()).ready!==true) throw Error('送信設定を確認してください');
    const active = ScriptApp.getProjectTriggers().filter(t => t.getHandlerFunction()==='sendHabitReminders');
    if(active.length>1) throw Error('重複トリガーを確認してください');
    if(!active.length) ScriptApp.newTrigger('sendHabitReminders').timeBased().everyMinutes(5).create();
    props.setProperty('SEND','enabled');
    console.log('配信設定完了');
  } finally { lock.releaseLock(); }
}
