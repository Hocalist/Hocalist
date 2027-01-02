'use client';

import { useEffect, useState } from 'react';

export type Post = {id:string;title:string;author:string;body:string;own:boolean;liked:boolean;saved:boolean;
  likes:number;photos:number;topic:string;version:number;replies:number};
type Reply = {id:string;body:string;author_name:string;is_author:boolean};
type Save = (data:Record<string,unknown>)=>Promise<boolean>;

async function read<T>(id:string,index?:number,signal?:AbortSignal):Promise<T> {
  const r=await fetch('/api/dashboard/seller-home?view=feed&post='+id+(index===undefined?'':'&photo='+index),{signal,cache:'no-store'});
  if (!r.ok) throw Error();
  return (await r.json()).content;
}

async function prepare(file:File) {
  if (!['image/jpeg','image/webp','image/png'].includes(file.type) || file.size>20000000) throw Error();
  const image=await createImageBitmap(file);
  try {
    const canvas=document.createElement('canvas');
    const scale=Math.min(1,960/Math.max(image.width,image.height));
    canvas.width=Math.max(1,Math.round(image.width*scale));
    canvas.height=Math.max(1,Math.round(image.height*scale));
    const ctx=canvas.getContext('2d');
    if(!ctx) throw Error();
    ctx.fillStyle='white';
    ctx.fillRect(0,0,canvas.width,canvas.height);
    ctx.drawImage(image,0,0,canvas.width,canvas.height);
    const data=canvas.toDataURL('image/jpeg',0.77).split(',')[1];
    if (!data || data.length>349528) throw Error();
    return data;
  } finally {image.close()}
}

export function FeedComposer({buyer,post,busy,save,cancel}:{buyer:boolean;post?:Post;busy:boolean;save:Save;cancel:()=>void}) {
  const [photos,setPhotos]=useState<string[]>([]);
  const [loading,setLoading]=useState(!!post?.photos);
  const [error,setError]=useState('');
  const [id]=useState(()=>post?.id??crypto.randomUUID());
  useEffect(()=>{
    if(!post?.photos) return;
    const controller=new AbortController();
    Promise.all(Array.from({length:post.photos},(_,i)=>read<string>(post.id,i,controller.signal))).then(data=>{
      if(!data.every(Boolean)) throw Error();
      setPhotos(data);
      setLoading(false);
    }).catch(()=>{if(!controller.signal.aborted)setError('Could not load the original photos. Reopen the post before editing.')});
    return ()=>controller.abort();
  },[post]);
  return <form className="sh-compose" onSubmit={e=>{
    e.preventDefault();
    const fields=new FormData(e.currentTarget);
    void save({action:post?'edit':'post',id,version:post?.version,photos,title:fields.get('title'),topic:fields.get('topic'),body:fields.get('body')});
  }}>
    <label>Topic<select name="topic" defaultValue={post?.topic}>
      {!buyer&&<option value="selling_tip">Selling tip</option>}<option value="buying_advice">Buying advice</option>
      <option value="meetup_tip">Meetup tip</option><option value="purchase_story">Purchase story</option>
    </select></label>
    <label>Headline<input name="title" required maxLength={120} defaultValue={post?.title}/></label>
    <label>Post<textarea name="body" maxLength={500} required defaultValue={post?.body}/></label>
    <div className="dashboard-photo-strip">{photos.map((photo,i)=><button key={i} type="button" disabled={busy||loading}
      onClick={()=>setPhotos(photos.filter((_,n)=>n!==i))}>
      <img src={'data:image/jpeg;base64,'+photo} alt={'Photo '+(i+1)} width="86" height="86"/>Remove
    </button>)}</div>
    {photos.length<4 && <label>Add photos ({photos.length}/4)<input disabled={busy||loading} type="file" multiple
      accept="image/jpeg,image/png,image/webp" onChange={async e=>{
        const files=Array.from(e.target.files??[]);
        e.target.value='';
        if(files.length+photos.length>4){setError('Choose up to four photos.');return}
        setError('');
        setLoading(true);
        try {setPhotos([...photos,...await Promise.all(files.map(prepare))])}
        catch {setError('Choose a smaller JPEG, PNG or WebP photo.')}
        finally {setLoading(false)}
      }}/></label>}
    {error && <p role="alert">{error}</p>}
    <button className="sh-primary" disabled={busy||loading}>{post?'Save changes':'Post to Feed'}</button>
    <button type="button" className="sh-link" onClick={cancel}>Cancel</button>
  </form>
}

export function FeedThread({post,save,busy,edit}:{post:Post;save:Save;busy:boolean;edit:()=>void}) {
  const [show,setShow]=useState(false);
  const [photos,setPhotos]=useState<string[]>([]);
  const [replies,setReplies]=useState<Reply[]>([]);
  const [report,setReport]=useState<string>();
  const [error,setError]=useState('');
  const [sent,setSent]=useState(false);
  const id=post.id;
  useEffect(()=>{
    if (!show) return;
    const controller=new AbortController();
    const signal=controller.signal;
    Promise.all([read<Reply[]>(id,undefined,signal),Promise.all(Array.from({length:post.photos},(_,i)=>read<string>(id,i,signal)))])
      .then(([list,images])=>{setReplies(list);setPhotos(images)})
      .catch(()=>{if(!signal.aborted)setError('Could not load this discussion. Reopen it to retry.')});
    return ()=>controller.abort();
  },[show,id,post.photos,post.version,post.replies]);
  return <>
    <button className="sh-link" aria-expanded={show} onClick={()=>{setShow(!show);setError('')}}>
      {show?'Close discussion':'Replies · '+post.replies+(post.photos?' · Photos '+post.photos:'')}
    </button>
    {post.own?<button className="sh-link" disabled={busy} onClick={edit}>Edit post</button>:<>
      <button className="sh-link" disabled={busy} onClick={()=>save({action:'hide',id})}>Hide post</button>
      <button className="sh-link" disabled={busy} onClick={()=>{setReport('post');setSent(false)}}>Report post</button>
    </>}
    {show && <>
      <div className="dashboard-photo-strip">{photos.map((photo,i)=><img key={i} width="180" height="180"
        alt={'Post photo '+(i+1)} src={'data:image/jpeg;base64,'+photo}/>)}</div>
      {replies.map(r=><article key={r.id}><strong>{r.author_name}</strong><p>{r.body}</p>
        {!r.is_author && <button className="sh-link" onClick={()=>{setReport(r.id);setSent(false)}}>Report reply</button>}
      </article>)}
      <form className="sh-compose" onSubmit={async e=>{
        e.preventDefault();
        const form=e.currentTarget;
        const body=new FormData(form).get('reply');
        if (await save({action:'reply',id,reply:crypto.randomUUID(),body})) form.reset();
      }}>
        <label>Reply<textarea name="reply" required maxLength={500}/></label>
        <button className="sh-primary" disabled={busy}>Send reply</button>
      </form>
    </>}
    {report && <form className="sh-compose" onSubmit={async e=>{
      e.preventDefault();
      const reason=new FormData(e.currentTarget).get('reason');
      if (!await save({action:'report',id,reply:report==='post'?undefined:report,reason})) return;
      setReport(undefined);
      setSent(true);
    }}>
      <label>Why are you reporting this {report==='post'?'post':'reply'}?<select name="reason">
        <option value="spam">Spam or scam</option><option value="harassment">Harassment</option>
        <option value="marketplace">Buying or selling in Feed</option><option value="other">Something else</option>
      </select></label>
      <button className="sh-primary" disabled={busy}>Submit report</button>
      <button className="sh-link" type="button" onClick={()=>setReport(undefined)}>Cancel</button>
    </form>}
    {sent&&<p role="status">Report submitted.</p>}
    {error&&<p role="alert">{error}</p>}
  </>
}
