'use client';

import { useEffect, useRef, useState } from 'react';
import BrowserAlerts from './BrowserAlerts';

type Preferences={offers:boolean;deals:boolean;messages:boolean;leads:boolean;revision:number};
type State={user:string;email:string;phone:string;emailVerified:boolean;phoneVerified:boolean;preferences:Preferences|null;
  lifecycle:null|{export?:{status:string;request_id:string};deletion?:{request_id:string;status:string;revision:number;cancelable:boolean};deletion_scope_note:string}};
type Cases={user:string;cases:{items:{id:string;reason:string;status:string;body:string;response?:string}[];next_cursor:string|null};
  reasons:{items:{code:string;label:string}[]}};
type Deletion={active_meetups:number;subscriptions:{plan:string;status:string}[];credits_minor:number;rewards_minor:number;payouts_minor:number};

async function request<T>(action:string,params:object={}):Promise<T> {
  const response=await fetch('/api/dashboard/account',{method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify({action,...params}),cache:'no-store'});
  const result=await response.json();
  if (!response.ok)throw Error(result.active?'Resolve active meetups before requesting deletion.':
    result.phoneExists?'This number is already linked to another Hocalist account. Sign in to that account to check its verification status.':
    result.invalidCode?'That code is incorrect or expired. Check it or request a new code.':
    response.status===503 && ['phone','verify','resend'].includes(action)?'Verification is temporarily unavailable. Please try again later.':
    response.status===429?'Please wait before requesting another code.':'Could not complete this action. Check your details and try again.');
  return result.data??result;
}

function SupportCases() {
  const [data,setData]=useState<Cases>();
  const [message,setMessage]=useState('');
  const [busy,setBusy]=useState(false);
  const key=useRef('');
  async function load(cursor?:string,issue?:object) {
    setBusy(true);
    setMessage('');
    try {
      if (issue && data) {
        key.current ||= crypto.randomUUID();
        await request('case',{...issue,user:data.user,key:key.current});
        key.current='';
        setMessage('Support request submitted.');
      }
      const next=await request<Cases>('cases',{cursor});
      if(cursor&&data)next.cases.items=[...data.cases.items,...next.cases.items];
      setData(next);
    } catch {setMessage('Could not load or submit support requests. Try again.')}
    finally {setBusy(false)}
  }
  return <details className="dashboard-confirm" onToggle={e=>{if(e.currentTarget.open)void load()}}>
    <summary>Help &amp; support</summary>
    {data&&<>
      <form className="dashboard-editor" onSubmit={e=>{
        e.preventDefault();
        const form=new FormData(e.currentTarget);
        void load(undefined,{reason:form.get('reason'),body:form.get('body')});
      }}>
        <label>Reason<select name="reason">{data.reasons.items.map(r=><option key={r.code} value={r.code}>{r.label}</option>)}</select></label>
        <label>How can we help?<textarea name="body" required minLength={10} maxLength={4000} onChange={()=>{key.current=''}}/></label>
        <button className="button primary" disabled={busy}>Send to support</button>
      </form>
      <h3>Your requests</h3>
      {data.cases.items.map(c=><article key={c.id}><strong>{c.reason} · {c.status.replaceAll('_',' ')}</strong>
        <p>{c.body}</p>{c.response&&<p>Hocalist · {c.response}</p>}</article>)}
      {data.cases.next_cursor&&<button className="button secondary" disabled={busy} onClick={()=>load(data.cases.next_cursor!)}>Load more</button>}
    </>}
    {message&&<p role="status">{message}</p>}
  </details>;
}

export default function AccountTools() {
  const [state,setState]=useState<State>();
  const [pending,setPending]=useState('');
  const [message,setMessage]=useState('');
  const [busy,setBusy]=useState(false);
  const [deletion,setDeletion]=useState<Deletion>();
  const status=useRef<HTMLParagraphElement>(null);
  useEffect(()=>{
    if(message)status.current?.scrollIntoView({block:'nearest'});
  },[message]);
  const lifecycle=state?.lifecycle;
  async function run(action='status',params:object={}) {
    setMessage('');
    setBusy(true);
    try {
      if(action!=='status') {
        const result=await request<unknown>(action,{user:state?.user,...params});
        if(action==='download') {
          const file=URL.createObjectURL(new Blob([JSON.stringify(result,null,2)],{type:'application/json'}));
          const a=document.createElement('a');
          a.href=file;
          a.download='Hocalist-account.json';
          a.click();
          window.setTimeout(()=>URL.revokeObjectURL(file),5000);
          return;
        }
        if(action==='phone') {
          if((result as {alreadyVerified?:boolean}).alreadyVerified){
            setMessage('This phone is already verified.');
          }else{
            setPending(String((params as {phone:string}).phone));
            setMessage('Enter the code sent to your phone.');
            return;
          }
        }
        if(action==='verify') {setPending('');setMessage('Phone verified.')}
        if(action==='resend') setMessage('Verification email requested.');
        if(action==='deletionReview') {setDeletion(result as Deletion);return}
        if(action==='deletionEmail') {
          const out=await fetch('/api/session/logout',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'});
          if(!out.ok) {setMessage('Email sent. Sign out before opening the email.');return}
          location.replace('/dashboard?deletion=email');
          return;
        }
        if(action==='cancelDeletion') setMessage('Deletion request canceled. Review your subscription separately.');
        if(action==='preferences')setMessage('Notification preferences saved.');
      }
      const next=await request<State>('status');
      if(state && state.user!==next.user){setPending('');setDeletion(undefined)}
      setState(next);
    } catch (e) { setMessage(e instanceof Error?e.message:'Account temporarily unavailable.'); }
    finally {setBusy(false)}
  }
  return <>
    <details className="dashboard-confirm" onToggle={e=>{if(e.currentTarget.open)void run()}}>
      <summary>Account &amp; verification</summary>
      {state&&<fieldset disabled={busy}>
        <legend>Contact verification</legend>
        <p>{state.email} · {state.emailVerified?'Verified':'Unverified'}</p>
        {!state.emailVerified && state.email && <button className="button secondary" onClick={()=>run('resend')}>Resend verification email</button>}
        <p>{state.phone?state.phone+' · '+(state.phoneVerified?'Verified':'Unverified'):'Add a phone number'}</p>
        {!pending?<form className="dashboard-editor" onSubmit={e=>{
          e.preventDefault();void run('phone',{phone:new FormData(e.currentTarget).get('phone')});
        }}>
          <label>Phone with country code<input type="tel" name="phone" required placeholder="+1" pattern="\+[1-9][0-9]{7,14}" title="Enter +1 followed by your US number, or use your country code."/></label>
          <button className="button secondary">Send code</button>
        </form>:<form className="dashboard-editor" onSubmit={e=>{
          e.preventDefault();void run('verify',{phone:pending,code:new FormData(e.currentTarget).get('code')});
        }}>
          <label>Code for {pending}<input name="code" inputMode="numeric" autoComplete="one-time-code" required pattern="[0-9]{4,10}"/></label>
          <button className="button primary">Verify phone</button>
          <button type="button" className="button secondary" onClick={()=>setPending('')}>Change number</button>
        </form>}
        {message&&<p ref={status} role="status">{message}</p>}
        <BrowserAlerts user={state.user}/>
        {state.preferences && <form className="dashboard-editor" key={state.preferences.revision} onSubmit={e=>{
          e.preventDefault();
          const form=new FormData(e.currentTarget);
          void run('preferences',{preferences:{revision:state.preferences!.revision,...Object.fromEntries(['offers','messages','deals','leads'].map(k=>[k,form.has(k)]))}});
        }}>
          <h3>Notifications</h3>
          {(['offers','messages','deals','leads'] as const).map(k=><label key={k}>
            <input type="checkbox" name={k} defaultChecked={state.preferences![k]}/> {k[0].toUpperCase()+k.slice(1)}
          </label>)}
          <button className="button secondary">Save preferences</button>
        </form>}
        <h3>Account data</h3>
        {lifecycle ? <>
          <button className="button secondary" onClick={()=>run('export')}>Request my data export</button>
          {lifecycle.export?.status==='ready' && <button className="button primary" onClick={()=>run('download',{id:lifecycle.export!.request_id})}>Download my data</button>}
          <p>{lifecycle.deletion_scope_note}</p>
          {lifecycle.deletion?<><p>Deletion request · {lifecycle.deletion.status}</p>
            {lifecycle.deletion.cancelable&&<button className="button secondary" onClick={()=>run('cancelDeletion',{id:lifecycle.deletion!.request_id,revision:lifecycle.deletion!.revision})}>Cancel deletion request</button>}
          </>:<button className="button secondary" onClick={()=>run('deletionReview')}>Review account deletion</button>}
          {deletion&&<section>
            <p>Active meetups {deletion.active_meetups} · Subscriptions {deletion.subscriptions.map(s=>s.plan).join(', ')||'None'}</p>
            <p>Credits ${(deletion.credits_minor/100).toFixed(2)} · Rewards ${(deletion.rewards_minor/100).toFixed(2)} · Payouts ${(deletion.payouts_minor/100).toFixed(2)}</p>
            <p>Finish or cancel active meetups first. We’ll sign you out after sending the email. Open its link in your browser or the Hocalist app to verify your identity and confirm.</p>
            <button className="button secondary" disabled={deletion.active_meetups>0} onClick={()=>run('deletionEmail')}>Send deletion email</button>
            <button className="button secondary" onClick={()=>setDeletion(undefined)}>Go back</button>
          </section>}
        </>:<p>Account data is currently unavailable.</p>}
      </fieldset>}
      {!state&&message&&<p role="status">{message}</p>}
    </details>
    <SupportCases/>
  </>;
}
