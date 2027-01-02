'use client';

import { useRef, useState } from 'react';
import type { DashboardRole } from '../lib/marketplace-dashboard';
import { listingJpeg } from './DealTools';
import { privatePhotoPath } from './ProfilePhoto';

type Review = {id:string; revision:number; rating:number; body:string; image_media_ids?:string[]; status:string};

export default function PurchaseReview({meeting,role}:{meeting:string;role:DashboardRole}) {
  const [open,setOpen] = useState(false);
  const [existing,setExisting] = useState<Review|null>(null);
  const [rating,setRating] = useState(0);
  const [body,setBody] = useState('');
  const [photos,setPhotos] = useState<string[]>([]);
  const [busy,setBusy] = useState(false);
  const [message,setMessage] = useState('');
  const key = useRef('');
  const buyer = role === 'buyer';
  const title = buyer ? 'Review seller' : 'Review buyer';
  async function send(data:object) {
    const response = await fetch('/api/dashboard/purchase-review',{
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({role,meeting,...data})
    });
    if (!response.ok) throw Error(response.status===409?'This purchase may already have a review.':'This purchase is unavailable for review. Refresh the meetup.');
    return (await response.json()).review as Review|null;
  }
  async function show() {
    setBusy(true);
    setMessage('');
    try {
      const saved = await send({action:'status'});
      setExisting(saved);
      setRating(saved?.rating ?? 0);
      setBody(saved?.body ?? '');
      setPhotos(saved?.image_media_ids ?? []);
      setOpen(true);
      key.current = '';
    } catch (e) { setMessage(e instanceof Error?e.message:'Could not load the review.'); }
    finally { setBusy(false); }
  }
  async function upload(files:File[]) {
    if (!files.length || files.length + photos.length > 4) {
      setMessage('Choose up to four photos.');
      return;
    }
    setBusy(true);
    setMessage('');
    key.current = '';
    try {
      for (const file of files) {
        const image = await listingJpeg(file);
        const response = await fetch('/api/dashboard/purchase-review',{
          method:'POST',headers:{'Content-Type':'image/jpeg','x-meeting-id':meeting,'x-upload-key':crypto.randomUUID()},body:image
        });
        if (!response.ok) throw Error();
        const {mediaId} = await response.json();
        setPhotos(current=>[...current,mediaId]);
      }
    } catch { setMessage('Could not add the photo. Try another image.'); }
    finally { setBusy(false); }
  }
  async function submit() {
    setBusy(true);
    setMessage('');
    key.current ||= crypto.randomUUID();
    try {
      const saved = await send({action:'submit',key:key.current,rating,body,photos,
        ...(existing ? {review:existing.id,revision:existing.revision} : {})});
      if (!saved) throw Error();
      setExisting(saved);
      setOpen(false);
      setMessage('Review saved.');
    } catch { setMessage('Could not save the review. Check whether this purchase has already been reviewed.'); }
    finally { setBusy(false); }
  }
  return <section className="dashboard-confirm" aria-label={title}>
    {!open ? <button className="button secondary" disabled={busy||(!buyer&&!!existing)} onClick={show}>
      {existing ? buyer?'Edit review':'Buyer reviewed' : title}
    </button> : <form className="dashboard-editor" onSubmit={event=>{event.preventDefault();void submit()}}>
      <h3>{title}</h3>
      <fieldset disabled={busy}><legend>Rating</legend>
        {[1,2,3,4,5].map(n=><button type="button" key={n} aria-label={n+' stars'} aria-pressed={rating===n}
          className="review-star" onClick={()=>{setRating(n);key.current=''}}>{n<=rating?'★':'☆'}</button>)}
      </fieldset>
      <label>Review (optional)<textarea disabled={busy} maxLength={1500} value={body}
        onChange={e=>{setBody(e.target.value);key.current=''}}/></label>
      {buyer && <><p>Keep personal information out of your review and photos.</p>
        <div className="dashboard-photo-strip">{photos.map((id,index)=><button type="button" disabled={busy} key={id}
          onClick={()=>{setPhotos(photos.filter(p=>p!==id));key.current=''}}>
          <img alt={'Review photo '+(index+1)} width="84" height="84" src={privatePhotoPath(id)}/>Remove
        </button>)}</div>
        {photos.length<4 && <label>Photos ({photos.length}/4)<input type="file" multiple disabled={busy}
          accept="image/jpeg,image/png,image/webp" onChange={e=>{void upload(Array.from(e.target.files ?? []));e.target.value=''}}/></label>}
      </>}
      <button className="button primary" disabled={busy||!rating}>{existing?'Update review':'Submit review'}</button>
      <button type="button" className="button secondary" disabled={busy} onClick={()=>{setOpen(false);setMessage('')}}>Cancel</button>
    </form>}
    {message && <p role="status">{message}</p>}
  </section>;
}
