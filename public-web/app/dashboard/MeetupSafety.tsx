'use client';

import { useEffect, useRef, useState } from 'react';

type Person = {id:string;name:string;status?:string;username?:string};
type Alert = {id:string;sent:boolean;created_at:string};
type Settings = {user:string;contacts:null|{username:string;enabled:boolean;allow_invites:boolean;device_ready:boolean;
  contacts:Person[];invitations:Person[];accepted:Person[];alerts:Alert[]};shares:{meeting:string;place:string;expires_at:string}[]};
type Status = {user:string;active:boolean;alert:boolean};
type Detail = {name:string;place:string;time:string;latitude:number|null;longitude:number|null;located_at:string;seen_at:string;
  sent:boolean;expires_at:string;contacts:{name:string;seen_at:string}[]};
const endpoint = '/api/dashboard/meetup-safety';
async function safety<T>(action:string,params:object={},signal?:AbortSignal):Promise<T> {
  const response = await fetch(endpoint,{method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify({action,...params}),signal,cache:'no-store'});
  if (!response.ok) throw Error();
  const result = await response.json();
  return 'data' in result ? result.data : result;
}

export function TrustedContacts() {
  const [settings,setSettings] = useState<Settings>();
  const [name,setName] = useState('');
  const [match,setMatch] = useState<Person|null>(null);
  const [message,setMessage] = useState('');
  const [busy,setBusy] = useState(false);
  const [details,setDetails] = useState<Detail|null>(null);
  const [selected,setSelected] = useState('');
  const contacts = settings?.contacts;
  async function update(action='settings',params:object={}) {
    setBusy(true);
    setMessage('');
    try {
      if (action==='lookup') {
        const found = await safety<Person|null>(action,params);
        setMatch(found);
        if (!found) setMessage('No available contact found for that username.');
      } else if (action==='alertDetails') {
        const result=await safety<Detail|null>(action,params);
        setDetails(result);
        if (!result) setMessage('This alert has ended.');
      } else {
        if (action!=='settings') await safety(action,{user:settings?.user,...params});
        setSettings(await safety<Settings>('settings'));
        setMatch(null);
        setDetails(null);
        if (action==='invite') setMessage('Invitation sent.');
      }
    } catch { setMessage('Could not complete that action. Check your connection and contact eligibility.'); }
    finally { setBusy(false); }
  }
  const contact = (id:string,choice:string,outgoing=false)=>update('contact',{id,choice,outgoing});
  return <details className="dashboard-confirm" onToggle={e=>{if(e.currentTarget.open)void update()}}>
    <summary>Trusted contacts &amp; live sharing</summary>
    <p>Only share with people you trust. Alerts cannot replace emergency services.</p>
    {settings?.shares.map(share=><article key={share.meeting}>
      <strong>Live sharing · {share.place}</strong>
      <p>Expires {new Date(share.expires_at).toLocaleString()}</p>
      <button className="button secondary" disabled={busy} onClick={()=>update('stopShare',{id:share.meeting})}>Stop sharing</button>
    </article>)}
    {settings && !contacts && <p>Trusted contacts are unavailable for this account.</p>}
    {contacts && <fieldset disabled={busy}>
      <legend>Trusted contacts</legend>
      <p>{contacts.username?'@'+contacts.username:'Choose a username to receive invitations.'}</p>
      <form className="dashboard-editor" onSubmit={e=>{e.preventDefault();void update('username',{username:new FormData(e.currentTarget).get('username')})}}>
        <label>Your username<input name="username" minLength={3} maxLength={24} required pattern="[a-zA-Z0-9_]+"/></label>
        <button className="button secondary">Save username</button>
      </form>
      <label><input type="checkbox" checked={contacts.allow_invites} onChange={e=>update('allow',{enabled:e.target.checked})}/> Allow invitations</label>
      <form className="dashboard-editor" onSubmit={e=>{e.preventDefault();void update('lookup',{username:name})}}>
        <label>Find by username<input value={name} required maxLength={25} onChange={e=>{setName(e.target.value);setMatch(null)}}/></label>
        <button className="button secondary">Find contact</button>
      </form>
      {match && <p>{match.name} · @{match.username} <button className="button primary"
        onClick={()=>update('invite',{id:match.id,username:match.username})}>Invite</button></p>}
      {contacts.invitations.map(p=><article key={p.id}><strong>{p.name} invited you</strong>
        <button className="button primary" onClick={()=>contact(p.id,'accept')}>Accept</button>
        <button className="button secondary" onClick={()=>contact(p.id,'remove')}>Decline</button>
        <button className="button secondary" onClick={()=>contact(p.id,'report')}>Report</button>
      </article>)}
      {contacts.contacts.map(p=><article key={p.id}>{p.name} · {p.status}
        <button className="button secondary" onClick={()=>contact(p.id,'remove',true)}>Remove</button>
      </article>)}
      {contacts.accepted.map(p=><article key={p.id}>You receive alerts from {p.name}
        <button className="button secondary" onClick={()=>contact(p.id,'remove')}>Remove</button>
      </article>)}
      <p>At least one accepted contact needs an active notification device.</p>
      <button className="button secondary" disabled={!contacts.enabled&&!contacts.contacts.some(p=>p.status==='Ready')}
        onClick={()=>update('enable',{enabled:!contacts.enabled})}>{contacts.enabled?'Disable safety alerts':'Enable safety alerts'}</button>
      {contacts.alerts.map(a=><article key={a.id}>
        <button className="button secondary" onClick={()=>{setSelected(a.id);void update('alertDetails',{id:a.id})}}>
          {a.sent?'Sent':'Received'} alert · {new Date(a.created_at).toLocaleString()}
        </button>
        {selected===a.id && details && <section>
          <p>Expires {new Date(details.expires_at).toLocaleString()}</p>
          {details.sent ? <><p>{details.contacts.map(p=>p.name+(p.seen_at?' · Seen':' · Awaiting acknowledgment')).join(', ')}</p>
            <button className="button secondary" onClick={()=>update('stopAlert',{id:a.id})}>End alert</button>
          </> : <><p>{details.name} · {details.place}</p>
            {details.latitude!==null && details.longitude!==null && <p>Last location {details.latitude}, {details.longitude} · {new Date(details.located_at).toLocaleTimeString()}</p>}
            {!details.seen_at && <button className="button primary" onClick={()=>update('acknowledge',{id:a.id})}>Acknowledge</button>}
          </>}
        </section>}
      </article>)}
    </fieldset>}
    {message && <p role="status">{message}</p>}
  </details>;
}

export function MeetupSafety({meeting}:{meeting:string}) {
  const [info,setInfo]=useState<Status>();
  const [message,setMessage]=useState('');
  const [url,setUrl]=useState('');
  const [busy,setBusy]=useState(false);
  const [alert,setAlert]=useState('');
  const watch=useRef<number|undefined>(undefined);
  const timer=useRef<number|undefined>(undefined);
  const session=useRef(0);
  function stopTracking() {
    session.current++;
    if (watch.current!==undefined) navigator.geolocation.clearWatch(watch.current);
    window.clearTimeout(timer.current);
    watch.current=undefined;
  }
  useEffect(()=>{
    const controller=new AbortController();
    safety<Status>('status',{id:meeting},controller.signal).then(setInfo).catch(()=>{
      if (!controller.signal.aborted) setMessage('Could not check sharing availability.');
    });
    return ()=>{controller.abort();stopTracking()};
  },[meeting]);
  async function start(action:'share'|'alert',live:boolean) {
    if (!info || busy) return;
    const emergency=action==='alert';
    if (!window.confirm(emergency?'Send a safety alert with your meetup details and live position to ready trusted contacts?':
        'Create a private link? Anyone with the link can see the meetup details'+(live?' and your live location.':'.')+
        (info.active?' This replaces your previous link.':''))) return;
    setBusy(true);
    setMessage('');
    const current=session.current;
    try {
      const point=live ? await new Promise<GeolocationPosition>((resolve,reject)=>
        navigator.geolocation.getCurrentPosition(resolve,reject,{enableHighAccuracy:true,maximumAge:0,timeout:12000})) : null;
      if (session.current!==current) return;
      const result=await safety<{id:string;token?:string;expires_at:string;duplicate?:boolean;queued?:number}>(action,{id:meeting,user:info.user,live});
      if (session.current!==current) return;
      if (emergency && result.duplicate) {setMessage('An alert was already queued. Check Trusted contacts.');return;}
      if (emergency) {
        setAlert(result.id);
        setMessage('Alert queued for '+result.queued+' trusted contact(s). Check Trusted contacts for acknowledgment.');
      } else {
        if (!result.token || !/^[a-f0-9]{64}$/.test(result.token)) throw Error();
        setUrl(location.origin+'/meetup-share#'+result.token);
        setInfo({...info,active:true});
        setMessage('Link expires '+new Date(result.expires_at).toLocaleTimeString()+'.');
      }
      stopTracking();
      if (!point) return;
      const tracking=session.current;
      let last=0;
      const send=async (position:GeolocationPosition)=>{
        if (session.current!==tracking || Date.now()-position.timestamp>60000 || Date.now()-last<12000) return;
        last=Date.now();
        const {latitude,longitude}=position.coords;
        try {
          const ok=await safety<boolean>(emergency?'alertPosition':'position',{id:result.id,user:info.user,latitude,longitude});
          if (!ok && session.current===tracking) { stopTracking();setMessage('Location updates ended.'); }
        } catch { if (session.current===tracking) setMessage('Location update failed. Check your connection.'); }
      };
      timer.current=window.setTimeout(()=>{stopTracking();setMessage('Location sharing expired.');setUrl('')},
        Math.max(0,Date.parse(result.expires_at)-Date.now()));
      watch.current=navigator.geolocation.watchPosition(send,()=>{stopTracking();setMessage('Location access ended. Check your sharing settings.')},
        {enableHighAccuracy:true,maximumAge:0});
      await send(point);
    } catch {setMessage('Could not start sharing. Check location permission and meetup eligibility.');}
    finally {setBusy(false);}
  }
  async function stop(emergency:boolean) {
    setBusy(true);
    stopTracking();
    try {
      await safety(emergency?'stopAlert':'stopShare',{user:info?.user,id:emergency?alert:meeting});
      if (emergency) setAlert('');
      else {setUrl('');if(info)setInfo({...info,active:false});}
      setMessage(emergency?'Alert ended.':'Sharing stopped.');
    } catch {setMessage('Could not confirm the stop. Retry in Trusted contacts.');}
    finally {setBusy(false);}
  }
  return <details className="dashboard-confirm">
    <summary>Meetup safety</summary>
    <p>Share only with trusted people. Keep this meetup open for live updates. Closing it stops new positions, but a link may remain accessible until you stop it or it expires.</p>
    <button className="button secondary" disabled={!info||busy||!!alert} onClick={()=>start('share',false)}>Share meetup</button>
    <button className="button secondary" disabled={!info||busy||!!alert} onClick={()=>start('share',true)}>Share live location</button>
    {url && <button className="button secondary" onClick={async()=>{
      try { await navigator.clipboard.writeText(url);setMessage('Private link copied.'); }
      catch { setMessage('Copy the link below.'); }
    }}>Copy private link</button>}
    {url && <input aria-label="Private meetup link" readOnly value={url} onFocus={e=>e.target.select()}/>}
    {info?.active && <button className="button secondary" disabled={busy} onClick={()=>stop(false)}>Stop sharing</button>}
    {info?.alert && !alert && <button className="button secondary" disabled={busy} onClick={()=>start('alert',true)}>Send safety alert</button>}
    {alert && <button className="button secondary" disabled={busy} onClick={()=>stop(true)}>End alert</button>}
    {message && <p role="status">{message}</p>}
    <TrustedContacts/>
  </details>;
}
