import {useEffect, useRef, useState} from 'react';
import {api, message} from './api.ts';
import {ranks, tagsFrom} from './cards.ts';
import type {Card, Source} from './cards.ts';
import {useStudyQuery} from './query.ts';

export type ManageRow = {
  id:string; source:boolean; title:string | null; category:string | null; card_type:string | null;
  study_tags:string[]; caption:string; card_count:number; rank:string; favorite:boolean; study_version:string;
};

const titleOf = (row:ManageRow) => row.title || row.caption || '無題';

function Batch({items,close,saved,setDirty}:{
  items:ManageRow[];close:()=>void;saved:(count:number)=>void;setDirty:(value:boolean)=>void;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const [rank,setRank] = useState('');
  const [plus,setPlus] = useState('');
  const [minus,setMinus] = useState('');
  const [error,setError] = useState('');
  const [busy,setBusy] = useState(false);
  const [confirm,setConfirm] = useState(false);
  const request = useRef('');
  const add = tagsFrom(plus), remove = tagsFrom(minus);
  const conflict = add.some(t => remove.includes(t));
  const empty = !rank && !add.length && !remove.length;
  useEffect(() => {
    dialog.current?.showModal();
    setDirty(true);
    return () => setDirty(false);
  },[setDirty]);

  async function save(){
    if (busy || conflict || empty) return;
    setBusy(true);
    setError('');
    try {
      const count = await api<number>('bulk_metadata',{
        request_id:request.current,rank,add,remove,
        items:items.map(({id,source,study_version}) => ({id,source,study_version})),
      });
      saved(count);
    } catch (e) {
      setError(message(e));
      setBusy(false);
    }
  }
  return <dialog ref={dialog} aria-labelledby="batch-title" onCancel={event=>{
    event.preventDefault();
    if (!busy) close();
  }}>
    <h2 id="batch-title">{items.length}件を一括編集</h2>
    <p className="muted">選択した原文と、その配下のカードが対象です。重要度は次回の割り当てから反映されます。</p>
    <details><summary>対象を確認</summary><ul>{items.map(row=><li key={row.id}>{titleOf(row)}</li>)}</ul></details>
    {confirm ? <div aria-live="polite">
      {rank && <p>重要度を {rank} に変更</p>}
      {!!add.length && <p>追加するタグ　{add.join('、')}</p>}
      {!!remove.length && <p>外すタグ　{remove.join('、')}</p>}
    </div> : <>
      <label className="field">重要度<select value={rank} onChange={e=>setRank(e.target.value)}>
        <option value="">変更しない</option>{ranks.map(r=><option key={r}>{r}</option>)}
      </select></label>
      <label className="field">追加するタグ<input placeholder="読点で区切って入力" value={plus} onChange={e=>setPlus(e.target.value)}/></label>
      <label className="field">外すタグ<input value={minus} onChange={e=>setMinus(e.target.value)}/></label>
      {conflict && <p role="alert">同じタグを追加と解除の両方に指定できません。</p>}
      {rank && items.some(row=>!row.card_count) && <p role="alert">カードが0枚の原文には重要度を設定できません。</p>}
    </>}
    {error && <p role="alert">{error}</p>}
    <div className="actions">
      <button disabled={busy} onClick={close}>キャンセル</button>
      {confirm && <button disabled={busy} onClick={()=>{setError('');setConfirm(false);}}>戻る</button>}
      {confirm ? <button className="primary" disabled={busy} onClick={()=>void save()}>{busy?'保存中…':items.length+'件を保存'}</button>
        : <button className="primary" disabled={empty || conflict || (!!rank && items.some(row=>!row.card_count))}
          onClick={()=>{request.current=crypto.randomUUID();setConfirm(true);}}>変更内容を確認</button>}
    </div>
  </dialog>;
}

export function Library({items,edit,favorite,changing,saved,setDirty}:{
  items:ManageRow[];edit:(row:ManageRow)=>void;favorite:(row:ManageRow)=>void;changing:boolean;
  saved:(count:number)=>void;setDirty:(value:boolean)=>void;
}) {
  const [checked,setChecked] = useState<string[]>([]);
  const [selected,select] = useState<ManageRow>();
  const [batch,setBatch] = useState(false);
  const rows = items.filter(row=>checked.includes(row.id));
  const button = useRef<HTMLButtonElement|null>(null);
  const panel = useRef<HTMLElement>(null);
  const scroll = useRef(0);
  const detail = useStudyQuery<{source:Source|null;cards:Card[]}>('manage_detail',{id:selected?.id},!!selected);
  useEffect(()=>{
    if (selected) panel.current?.focus();
  },[selected]);
  function close(){
    select(undefined);
    requestAnimationFrame(()=>{
      button.current?.focus({preventScroll:true});
      window.scrollTo(0,scroll.current);
    });
  }
  return <div className={'library'+(selected?' inspecting':'')} onKeyDown={e=>{
    if (selected && !batch && e.key==='Escape') close();
  }}>
    <div className="index-pane">
      {!!rows.length && <div className="bulk-bar">
        <strong>{rows.length}件選択中</strong>
        <button className="primary" onClick={()=>setBatch(true)}>一括編集</button>
        <button onClick={()=>setChecked([])}>選択解除</button>
      </div>}
      {batch && <Batch items={rows} close={()=>setBatch(false)} saved={saved} setDirty={setDirty}/>}
      <table aria-label="カード一覧">
        <colgroup>{['check','star','level','subject','name','count','edit'].map(x=><col className={x} key={x}/>)}</colgroup>
        <thead><tr>
          <th><input aria-label="このページをすべて選択" type="checkbox" checked={rows.length===items.length}
            ref={node=>{if(node) node.indeterminate=!!rows.length && rows.length<items.length;}}
            onChange={e=>setChecked(e.target.checked?items.map(r=>r.id):[])}/></th>
          <th aria-label="お気に入り">★</th><th>重要度</th><th className="subject">科目</th>
          <th className="name">タイトル</th><th className="count">枚数</th><th>操作</th>
        </tr></thead>
        <tbody>{items.map(row=><tr key={row.id} className={row.id===selected?.id?'current':''}
          onClick={event=>{
            if ((event.target as Element).closest('input,label,button:not(.title-link)')) return;
            if (!selected) scroll.current=window.scrollY;
            button.current=event.currentTarget.querySelector('.title-link');
            select(row);
          }}>
          <td><label><input type="checkbox" aria-label={titleOf(row)+'を選択'} checked={checked.includes(row.id)}
            onChange={e=>setChecked(e.target.checked?[...checked,row.id]:checked.filter(id=>id!==row.id))}/></label></td>
          <td><button className="star" aria-label={titleOf(row)+' お気に入り'} disabled={changing} aria-pressed={row.favorite}
            onClick={()=>favorite(row)}>{row.favorite?'★':'☆'}</button></td>
          <td><span className="level-label" data-high={row.rank.startsWith('A')}>{row.rank}</span></td>
          <td className="subject" title={row.category||'その他'}>{row.category||'その他'}</td>
          <td className="name"><button className="title-link" title={titleOf(row)} aria-expanded={row.id===selected?.id}>{titleOf(row)}</button></td>
          <td className="count">{row.card_count}</td>
          <td><button onClick={()=>edit(row)}>編集</button></td>
        </tr>)}</tbody>
      </table>
    </div>
    {selected && <aside ref={panel} tabIndex={-1} aria-label="カード詳細">
      <div className="panel-head"><strong>カード詳細</strong><button onClick={close}>閉じる</button></div>
      <p className="muted">{selected.category || 'その他'} · {selected.rank} · {selected.card_type || '旧形式'} · {selected.card_count}枚</p>
      <h2>{titleOf(selected)}</h2>
      <p className="muted">{selected.study_tags.join('、')}</p>
      {detail.loading && <p role="status">読み込み中…</p>}
      {detail.error && <p role="alert">{detail.error} <button onClick={detail.refresh}>再読み込み</button></p>}
      {detail.data && <p className="preserve">{detail.data.source?.source_text || detail.data.cards[0]?.question || '該当するカードがありません。'}</p>}
      {detail.data?.cards.map(card=><details key={card.id}><summary>{card.question}</summary><p className="preserve">{card.answer}</p></details>)}
      <button className="primary" onClick={()=>edit(selected)}>このカードを編集</button>
    </aside>}
  </div>;
}
