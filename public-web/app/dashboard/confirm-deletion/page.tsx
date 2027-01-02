'use client';

import {useEffect,useState} from 'react';
import '../dashboard.css';

type Review={user:string;automatic:boolean;review:{credits_minor:number;rewards_minor:number;payouts_minor:number;
  active_meetups:number;subscriptions:{plan:string}[]}};

async function send(url:string,body:object) {
  const response=await fetch('/api/dashboard/'+url,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)});
  if(!response.ok)throw Error();
  return response.json();
}

export default function ConfirmDeletion(){
  const [review,setReview]=useState<Review>();
  const [phrase,setPhrase]=useState('');
  const [message,setMessage]=useState('');
  const [busy,setBusy]=useState(false);
  const [done,setDone]=useState(false);
  async function preview(){
    setReview(await send('deletion',{action:'preview'}));
  }
  useEffect(()=>{
    if(new URLSearchParams(location.search).get('fresh')==='1'){
      setBusy(true);
      preview().catch(()=>setMessage('Sign in again with the account that requested this email.')).finally(()=>setBusy(false));
    }
  },[]);
  async function login(form?:FormData){
    setMessage('');
    setBusy(true);
    try{
      if(!form){
        const result=await send('auth',{mode:'google',deletion:true});
        location.assign(result.url);
        return;
      }
      await send('login',{email:form.get('email'),password:form.get('password')});
      await preview();
    }catch{setMessage('Check the account and email link. Request a new link if it expired.')}
    finally{setBusy(false)}
  }
  async function confirm(){
    if(!review||phrase!=='DELETE ACCOUNT'||busy)return;
    setBusy(true);
    setMessage('');
    try{
      const result=await send('deletion',{action:'confirm',user:review.user,phrase});
      setDone(true);
      setMessage(result.renewalsStopped?'Deletion request recorded. Future renewals stopped.':'Deletion request recorded. Renewal status is still being checked.');
    }catch{setMessage('Could not verify the request. Use the Hocalist app if you need an authenticator code, or request a fresh link.')}
    finally{setBusy(false)}
  }
  return <main className="dashboard-shell dashboard-welcome">
    <section className="dashboard-card dashboard-sign-in">
      <h1>Review account deletion</h1>
      {done?<a href="/dashboard">Return to Hocalist</a>:review?<form onSubmit={e=>{e.preventDefault();void confirm()}}>
        <p>Active meetups {review.review.active_meetups} · Subscriptions {review.review.subscriptions.map(s=>s.plan).join(', ')||'None'}</p>
        <p>Credits ${(review.review.credits_minor/100).toFixed(2)} · Rewards ${(review.review.rewards_minor/100).toFixed(2)} · Payouts ${(review.review.payouts_minor/100).toFixed(2)}</p>
        <p>{review.automatic?'Deletion may proceed after 48 hours. You can cancel from Account settings before then.':'Hocalist will review outstanding balances and obligations before deletion.'}</p>
        <label>Type DELETE ACCOUNT to confirm<input autoComplete="off" value={phrase} onChange={e=>setPhrase(e.target.value)}/></label>
        <button className="button primary" disabled={phrase!=='DELETE ACCOUNT'||busy}>Confirm deletion request</button>
        <a href="/dashboard">Cancel</a>
      </form>:<>
        <p>Sign in again with the account that requested this email.</p>
        <form onSubmit={e=>{e.preventDefault();void login(new FormData(e.currentTarget))}}>
          <label>Email<input type="email" name="email" autoComplete="username" required/></label>
          <label>Password<input type="password" name="password" autoComplete="current-password" required/></label>
          <button className="button primary" disabled={busy}>Sign in</button>
        </form>
        <button className="button secondary" disabled={busy} onClick={()=>login()}>Continue with Google</button>
      </>}
      {message&&<p role="status">{message}</p>}
    </section>
  </main>;
}
