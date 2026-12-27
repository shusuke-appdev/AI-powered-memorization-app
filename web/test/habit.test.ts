import {test} from 'node:test';
import assert from 'node:assert/strict';
import {shift,streak} from '../src/habit.ts';

test('Sunday and Monday can both be protected; two misses that week reset',()=>{
  const week=[true,false,false,true,false,true].map((hit,i)=>({
    day:shift('2026-12-19',i),goal:8,done:hit?8:0,remaining:3,overdue:null,full_done:false
  }));
  const s=streak(week,'2026-12-24');
  assert.deepEqual([...s.labels.values()],['達成','保護','保護','達成','未達','達成']);
  assert.deepEqual([s.total,s.current,s.best,s.available],[3,1,2,false]);
  assert.equal(streak(week.slice(0,2),'2026-12-20').available,true);
});
