export type Day = {day:string;goal:number;done:number;remaining:number;full_done:boolean;overdue:number|null};
export const weekday=(day:string)=>(new Date(day+'T00:00:00Z').getUTCDay()+6)%7;
export function shift(day:string,n:number){
  const date=new Date(day+'T00:00:00Z');
  date.setUTCDate(date.getUTCDate()+n);
  return date.toISOString().slice(0,10);
}
export function streak(days:Day[],today:string){
  let current=0,best=0,total=0,used='';
  const labels=new Map<string,string>();
  for(const row of days){
    if(row.day>today || !row.goal) continue;
    const monday=shift(row.day,-weekday(row.day));
    if(row.done>=row.goal){
      current++;total++;best=Math.max(best,current);
      labels.set(row.day,row.full_done?'完了':'達成');
    }else if(row.day===today) labels.set(row.day,'途中');
    else if(current && used!==monday){
      used=monday;labels.set(row.day,'保護');
    }else{
      current=0;labels.set(row.day,'未達');
    }
  }
  return {current,best,total,labels,available:used!==shift(today,-weekday(today))};
}
