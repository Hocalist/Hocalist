'use client';
import {useEffect,useState} from 'react';
import {StoreCheckout,StoreCheckouts} from './Payments';
import {privatePhotoPath} from './ProfilePhoto';

type Listing={id:string;title:string;description:string;price:string;photos:string[];seller?:string};
export async function shop(action:string,values:Record<string,unknown>={},signal?:AbortSignal) {
 const response=await fetch('/api/dashboard/shopping',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({action,...values}),signal});
 if(!response.ok)throw Error();
 return response.json();
}
async function saveListing(id:string,saved:boolean){await shop('save',{id,saved})}
export function SavedListings({open}:{open:(id:string)=>void}){
 const [items,setItems]=useState<Listing[]>();
 const [error,setError]=useState(false);
 useEffect(()=>{
   const controller=new AbortController();
   shop('saved',{},controller.signal)
     .then(r=>setItems(r.items))
     .catch(()=>{if(!controller.signal.aborted)setError(true)});
   return ()=>controller.abort();
 },[]);
 return <>
  {error&&<p role="alert">Could not load saved listings.</p>}
  {items?.length===0&&<p>No saved listings yet.</p>}
  {items?.map(item=><article key={item.id}><h3>{item.title}</h3><p>{item.price}</p>
   {item.seller&&<button className="button secondary" onClick={()=>open(item.seller!)}>View Store</button>}
   <button className="dashboard-close" onClick={async()=>{
    try{await saveListing(item.id,false);setItems(items.filter(row=>row.id!==item.id))}
    catch{setError(true)}
   }}>Remove</button></article>)}
 </>;
}
export function BuyerStore({id,listing}:{id:string;listing?:string}){
 const [rows,setRows]=useState<Listing[]>();
 const [error,setError]=useState(false);
 const [selected,setSelected]=useState<Listing>();
 const [saved,setSaved]=useState<string[]>([]);
 const [menu,setMenu]=useState(false);
 const [report,setReport]=useState('');
 const [message,setMessage]=useState('');
 const [busy,setBusy]=useState(false);
 useEffect(()=>{
  const controller=new AbortController();
  shop('store',{id},controller.signal)
    .then(data=>{setRows(data.items);setSelected(data.items.find((row:Listing)=>row.id===listing))}).catch(()=>{if(!controller.signal.aborted)setError(true)});
  shop('saved',{},controller.signal).then(data=>{
    if(!controller.signal.aborted)setSaved(data.items.map((r:Listing)=>r.id));
  }).catch(()=>{if(!controller.signal.aborted)setMessage('Saved listings are unavailable.')});
  return ()=>controller.abort();
 },[id,listing]);
 if(error)return <p role="alert">This Store is unavailable.</p>;
 if(!rows)return <p>Opening Store…</p>;
 async function toggle(item:Listing){
   const add=!saved.includes(item.id);
   setBusy(true);setMessage('');
   try{
     await saveListing(item.id,add);
     setSaved(add?[...saved,item.id]:saved.filter(v=>v!==item.id));
     setMessage(add?'Listing saved.':'Listing removed from saved listings.');
   }catch{setMessage('Could not save this listing. Try again.')}
   finally{setBusy(false)}
 }
 const photo=(item:Listing,i:number)=><img key={item.photos[i]} src={privatePhotoPath(item.photos[i])} alt={'Listing photo '+(i+1)}/>;
 return <div className="buyer-store"><StoreCheckouts seller={id}>
  {rows.length===0&&<p>No published listings.</p>}
  {selected?<article>
   <button className="text-link" onClick={()=>{setSelected(undefined);setMenu(false);setMessage('');setReport('')}}>Back to Store</button>
   <div className="listing-head"><h3>{selected.title}</h3>
    <button disabled={busy} className="text-link" aria-label={saved.includes(selected.id)?'Remove bookmark':'Bookmark listing'} onClick={()=>toggle(selected)}><svg width="24" height="24" viewBox="0 0 24 24" aria-hidden="true"><path d="M6 3h12v18l-6-4-6 4z" stroke="currentColor" strokeWidth="2" fill={saved.includes(selected.id)?'currentColor':'none'}/></svg></button>
   </div>
   <div className="store-photos" tabIndex={0} aria-label="Listing photos" onContextMenu={e=>{e.preventDefault();setMenu(true)}}>{selected.photos.map((_,i)=>photo(selected,i))}</div>
   <p>{selected.description}</p><strong>{selected.price}</strong>
   <StoreCheckout id={selected.id} price={selected.price}/>
   <button className="text-link" onClick={()=>setMenu(!menu)}>Listing options</button>
   {menu&&<div className="dashboard-row-actions">
     <button disabled={busy} className="button secondary" onClick={()=>toggle(selected)}>{saved.includes(selected.id)?'Remove bookmark':'Save listing'}</button>
     <button className="dashboard-close" onClick={()=>setReport('listing')}>Report listing</button>
     <button className="dashboard-close" onClick={()=>setReport('seller')}>Report seller</button>
   </div>}
   {report&&<div><p>Send this {report} report to Hocalist?</p>
    <button className="button primary" disabled={busy} onClick={async()=>{
      setBusy(true);
      try{await shop('report',{id:selected.id,kind:report});setReport('');setMenu(false);setMessage('Report submitted.')}
      catch{setMessage('Could not send the report. Try again.')}
      finally{setBusy(false)}
    }}>Send report</button><button className="text-link" onClick={()=>setReport('')}>Cancel</button></div>}
  </article>:rows.map(item=><article key={item.id} className="store-item">
    <button className="store-details" onClick={()=>{setSelected(item);setMessage('')}} onContextMenu={e=>{
      e.preventDefault();setSelected(item);setMenu(true);setMessage('');
    }}>
     {item.photos.length>0&&photo(item,0)}
     <span><strong>{item.title}</strong><span>{item.price}</span></span>
    </button>
    <StoreCheckout id={item.id} price={item.price}/>
  </article>)}
  {message&&<p role="status">{message}</p>}
 </StoreCheckouts></div>;
}

