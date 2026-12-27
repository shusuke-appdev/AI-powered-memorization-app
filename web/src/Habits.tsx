import {useState} from 'react';
import {api,message} from './api.ts';
import {useStudyQuery} from './query.ts';
import {shift,streak,weekday,type Day} from './habit.ts';
export type {Day};

export function Calendar({today,days,past}:{today:string;days:Day[];past:string[]}){
  const [month,setMonth]=useState(today.slice(0,7));
  const [period,setPeriod]=useState('30');
  const [selected,select]=useState(today);
  const history=streak(days,today);
  const start=month+'-01';
  const dates=Array.from({length:31},(_,i)=>shift(start,i)).filter(d=>d.startsWith(month));
  const data=days.filter(r=>r.goal && r.day<today && (period==='month'?r.day.startsWith(month):
    period==='all'||r.day>=shift(today,-Number(period))));
  const rate=(n:number)=>data.length?(100*n/data.length).toFixed(1)+'%':'集計対象なし';
  const pastSet=new Set(past);
  const day=days.find(r=>r.day===selected);
  const label=(d:string)=>history.labels.get(d)??(pastSet.has(d)?'履歴':'');
  return <section className="habit">
    <h2>連続 {history.current}日</h2>
    <p>最長 {history.best}日 · 累計 {history.total}日 · 今週の保護 {history.available?'残り1日':'使用済み'}</p>
    <label>学習カレンダー <input type="month" value={month} max={today.slice(0,7)}
      onChange={e=>{if(/^\d{4}-\d\d$/.test(e.target.value))setMonth(e.target.value)}}/></label>
    <div className="calendar">
      {Array.from('月火水木金土日',s=><span key={s}>{s}</span>)}
      {dates.map((d,i)=><button key={d} style={{gridColumnStart:i?undefined:weekday(d)+1}}
        aria-pressed={selected===d} disabled={d>today} onClick={()=>select(d)}>
        {Number(d.slice(-2))}<small data-label={label(d)}>{label(d)}</small></button>)}
    </div>
    <p aria-live="polite">{selected}　{label(selected)==='履歴'?'学習履歴あり':label(selected)}
      {day?.goal && !day.done && !day.remaining?' · 未着手':
        day?.goal? ' · 継続 '+day.done+'/'+day.goal+'問 · 通常版あと'+day.remaining+'問':''}</p>
    <p className="muted">完了＝通常版完了　達成＝継続目標のみ達成　履歴＝導入前の学習</p>
    <label>集計期間 <select value={period} onChange={e=>setPeriod(e.target.value)}>
      <option value="7">直近7日</option><option value="30">直近30日</option>
      <option value="month">選択月</option><option value="all">全期間</option>
    </select></label>
    <p>継続率 {rate(data.filter(r=>r.done>=r.goal).length)} · 通常版完了率 {rate(data.filter(r=>r.full_done).length)}</p>
    <p className="muted">本日を除く対象 {data.length}日 · 期末の期限超過 {data.at(-1)?.overdue==null?'未集計':data.at(-1)!.overdue+'件'}</p>
  </section>;
}

async function device(){
  if(!('serviceWorker' in navigator) || !('PushManager' in window)) return null;
  return (await navigator.serviceWorker.getRegistration())?.pushManager.getSubscription();
}
export async function unregisterDevice(){
  const sub=await device();
  if(sub){
    try {await api('reminders',{remove:sub.endpoint});}
    finally {await sub.unsubscribe();}
  }
}
type Preferences={email?:string;push?:string};
export function NotificationSettings(){
  const settings=useStudyQuery<Preferences>('reminders');
  const [info,show]=useState('');
  const [busy,setBusy]=useState(false);
  const prefs=settings.data;
  if(settings.error)return <p role="alert">通知設定を取得できません。<button onClick={settings.refresh}>設定を再取得</button></p>;
  if(!prefs) return null;
  return <details className="reminders" open={new URLSearchParams(location.search).get("settings")==="1"}><summary>学習リマインダー（日本時間）</summary>
    <p>通常版を完了すると、その日の通知は止まります。{import.meta.env.VITE_HABIT_EMAIL==='enabled'?'メールはログイン先に届きます。':'メール通知は準備中です。'}設定時刻から数分遅れる場合があります。iPhoneではホーム画面に追加してから通知を許可してください。</p>
    <form onSubmit={async e=>{
      e.preventDefault();
      const values=new FormData(e.currentTarget);
      setBusy(true);show('');
      try{
        await api('reminders',{email:values.has('mail')?values.get('email'):null,push:values.has('notify')?values.get('push'):null});
        show('通知設定を保存しました。');settings.refresh();
      }catch(err){show(message(err));}finally{setBusy(false);}
    }}>
      <label><input type="checkbox" name="mail" disabled={import.meta.env.VITE_HABIT_EMAIL!=='enabled'} defaultChecked={!!prefs.email}/>メール</label>
      <input required aria-label="メール時刻" type="time" name="email" defaultValue={prefs.email?.slice(0,5)||'08:00'}/>
      <label><input type="checkbox" name="notify" defaultChecked={!!prefs.push}/>プッシュ</label>
      <input required aria-label="プッシュ時刻" type="time" name="push" defaultValue={prefs.push?.slice(0,5)||'20:00'}/>
      <button disabled={busy}>通知設定を保存</button>
    </form>
    <div className="actions"><button disabled={busy} onClick={async()=>{
      setBusy(true);
      try {
        const key=import.meta.env.VITE_WEB_PUSH_PUBLIC_KEY;
        if(!key||!('PushManager' in window)||!('Notification' in window))throw Error('この環境ではプッシュ通知を登録できません。');
        if(await Notification.requestPermission()!=='granted')throw Error('通知が許可されていません。');
        await navigator.serviceWorker.register('/sw.js');
        const reg=await navigator.serviceWorker.ready;
        const subscription=await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:key});
        await api('reminders',{subscription});
        show('端末を登録しました。プッシュを有効にして設定を保存してください。');
      } catch(err){show(message(err));}finally{setBusy(false);}
    }}>この端末を登録</button>
    <button onClick={()=>unregisterDevice().then(()=>show('登録を解除しました。')).catch(err=>show(message(err)))}>端末の登録解除</button></div>
    <p role="status">{info}</p></details>;
}
