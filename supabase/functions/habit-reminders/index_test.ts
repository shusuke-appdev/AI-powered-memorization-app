import {handler} from './index.ts';

Deno.test('restricted channels, dry run and individual email handoff',async()=>{
  const original=globalThis.fetch;
  const calls:string[]=[];
  const env:Record<string,string>={
    HABIT_MAIL_SECRET:'mail',HABIT_CRON_SECRET:'cron',SUPABASE_SERVICE_ROLE_KEY:'fake',
    SUPABASE_URL:'https://example.test',HABIT_SEND:'off'
  };
  const prior=Object.fromEntries(Object.keys(env).map(k=>[k,Deno.env.get(k)]));
  function request(key:string,body={}){
    return handler(new Request('https://example.test',{method:'POST',headers:{'x-habit-key':key},body:JSON.stringify(body)}));
  }
  try{
    for(const [k,v] of Object.entries(env)) Deno.env.set(k,v);
    globalThis.fetch=async(url,opts)=>{
      const action=String(url).split('/').pop()!;
      const payload=JSON.parse(String((opts as RequestInit)?.body));
      calls.push(action);
      if(action==='habit_tick')return new Response(null,{status:204});
      if(payload.channel_in!=='email')throw Error('wrong channel');
      return Response.json(payload.claim?[{email:'user@example.test',remaining:4,achieved:true}]:['ticket']);
    };
    if((await request('invalid')).status!==403) throw Error('access');
    await request('mail');await request('cron');
    if(calls.join()!=='habit_tick')throw Error('dry run');
    Deno.env.set('HABIT_SEND','enabled');
    const [token]=await (await request('mail')).json();
    const result=await (await request('mail',{token})).json();
    if(result.recipient!=='user@example.test'||!result.text.includes('あと4問'))throw Error('payload');
  }finally{
    globalThis.fetch=original;
    for(const [k,v] of Object.entries(prior)){
      if(v===undefined)Deno.env.delete(k);else Deno.env.set(k,v);
    }
  }
});
