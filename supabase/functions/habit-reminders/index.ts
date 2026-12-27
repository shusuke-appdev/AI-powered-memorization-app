// Called only by Cron or the private Apps Script project. No browser credentials.
import webpush from 'npm:web-push@3.6.7';

function secret(name:string){
  const s=Deno.env.get(name);
  if(!s)throw Error('missing configuration');
  return s;
}
async function rpc(name:string,params:object){
  const service=secret('SUPABASE_SERVICE_ROLE_KEY');
  const response=await fetch(secret('SUPABASE_URL')+'/rest/v1/rpc/'+name,{
    method:'POST',headers:{apikey:service,authorization:'Bearer '+service,'Content-Type':'application/json'},
    body:JSON.stringify(params),redirect:'error'
  });
  if(!response.ok)throw Error('database unavailable');
  return response.status===204 ? null : response.json();
}
function content(row:{achieved:boolean;remaining:number}){
  return row.achieved?'今日の継続は達成しました。通常版はあと'+row.remaining+'問です。':
    '今日の復習があります。まずは軽量版から始めましょう。';
}
export async function handler(request:Request, config?:{mailDigest?:string}){
  try {
    if(request.method!=='POST')return new Response(null,{status:405});
    const key=request.headers.get('x-habit-key');
    if(!key)return new Response(null,{status:403});
    const expected=config?.mailDigest ?? Deno.env.get('HABIT_MAIL_DIGEST');
    let mail=key===Deno.env.get('HABIT_MAIL_SECRET');
    if(expected && key.startsWith('mail-') && key.length===77){
      const bytes=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(key));
      mail=Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,'0')).join('')===expected;
    }
    let vaultKeys;
    if(!mail && key!==Deno.env.get('HABIT_CRON_SECRET')){
      if(!/^[a-f0-9]{64}$/.test(key))return new Response(null,{status:403});
      const bootstrap=(await request.json()).bootstrap===true;
      vaultKeys=await rpc('habit_push_config',{candidate:key,initial_keys:bootstrap?webpush.generateVAPIDKeys():null});
      if(!vaultKeys)return new Response(null,{status:403});
      if(bootstrap)return Response.json([]);
    }
    const call=(claim?:string,outcome?:string)=>rpc('habit_delivery',{
      channel_in:mail?'email':'push',claim:claim??null,outcome:outcome??null
    });
    if(!mail)await rpc('habit_tick',{});
    if(!vaultKeys && !(mail && config?.mailDigest) && Deno.env.get('HABIT_SEND')!=='enabled')return Response.json([]);
    if(mail){
      const {token,outcome,check}=await request.json();
      if(check===true)return Response.json({ready:true});
      if(!token)return Response.json(await call());
      const [item]=await call(token,outcome);
      return Response.json(item?{recipient:item.email,text:content(item)}:null);
    }
    const vapidDetails=vaultKeys?{...vaultKeys,subject:secret('SUPABASE_URL')}:{subject:secret('VAPID_SUBJECT'),publicKey:secret('VAPID_PUBLIC_KEY'),privateKey:secret('VAPID_PRIVATE_KEY')};
    for(const token of await call()){
      const [item]=await call(token);
      if(!item)continue;
      let status='unknown';
      try {
        const info=webpush.generateRequestDetails(item.subscription,JSON.stringify({body:content(item)}),{vapidDetails,TTL:300});
        const res=await fetch(info.endpoint,{method:'POST',body:info.body,headers:info.headers,redirect:'error',signal:AbortSignal.timeout(8000)});
        status=res.ok?'sent':[404,410].includes(res.status)?'expired':'failed';
      } catch { /* An uncertain delivery must not be sent twice. */ }
      await call(token,status);
    }
    return Response.json([]);
  }catch{return new Response(null,{status:503});}
}
if(import.meta.main)Deno.serve(request=>handler(request));
