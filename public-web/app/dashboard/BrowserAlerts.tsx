'use client';

import { useEffect, useState } from 'react';

export default function BrowserAlerts({user}:{user:string}) {
  const [available,setAvailable]=useState(false);
  const [enabled,setEnabled]=useState(false);
  const [message,setMessage]=useState('');
  const [busy,setBusy]=useState(false);
  async function send(action:string,subscription?:PushSubscription) {
    const response=await fetch('/api/dashboard/browser-push',{method:'POST',headers:{'Content-Type':'application/json'},
      body:JSON.stringify({action,subscription:subscription?.toJSON(),user})});
    if(!response.ok)throw Error();
    return response.json();
  }
  useEffect(()=>{
    if(!('Notification' in window && 'serviceWorker' in navigator && 'PushManager' in window)){
      setMessage('Use a regular browser window that supports notifications.');
      return;
    }
    let active=true;
    send('status').then(status=>{
      if(active){setAvailable(status.available||status.enabled);setEnabled(status.enabled)}
    }).catch(()=>{if(active)setMessage('Browser alerts are temporarily unavailable.')});
    return ()=>{active=false};
  },[user]);
  async function toggle() {
    setBusy(true);
    setMessage('');
    try {
      if(enabled) {
        await send('remove');
        const registration=await navigator.serviceWorker.getRegistration('/dashboard');
        const subscription=await registration?.pushManager.getSubscription();
        await subscription?.unsubscribe();
        setEnabled(false);
      } else {
        if(await Notification.requestPermission()!=='granted') {
          setMessage('Allow notifications in your browser settings to enable alerts.');
          return;
        }
        const status=await send('status');
        if(!status.available)throw Error();
        const registration=await navigator.serviceWorker.register('/dashboard-alerts.js',{scope:'/dashboard'});
        const ready=await navigator.serviceWorker.ready;
        if(ready.scope!==registration.scope)throw Error();
        let subscription=await registration.pushManager.getSubscription();
        // A browser can retain a subscription from an earlier deployment.
        // The push provider rejects sends signed with a different key.
        const previousKey=subscription?.options?.applicationServerKey;
        if(previousKey){
          const encoded=btoa(String.fromCharCode(...new Uint8Array(previousKey)))
            .replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');
          if(encoded!==status.publicKey){
            await subscription!.unsubscribe();
            subscription=null;
          }
        }
        subscription??=await registration.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:status.publicKey});
        await send('subscribe',subscription);
        setEnabled(true);
      }
    } catch {setMessage('Could not update browser alerts. Try again.')}
    finally {setBusy(false)}
  }
  return <>{available&&<section><p>Get alerts for messages, offers and meetups on this browser, even when the dashboard is closed.</p>
    <button className="button secondary" disabled={busy} onClick={toggle}>{enabled?'Stop browser alerts':'Enable browser alerts'}</button>
  </section>}{message&&<p role="status">{message}</p>}</>;
}
