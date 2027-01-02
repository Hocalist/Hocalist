import React,{useEffect,useState} from 'react';
import ProfilePhoto from './ProfilePhoto';
import { TrustedContacts } from './MeetupSafety';
import AccountTools from './AccountTools';
import { SellerVerification, VehicleDetails } from './ProfileVerification';

type Role='buyer'|'seller';
type Area='profile'|'address'|'visibility'|'categories'|'places';
type Fields=Record<string,string|number|null|boolean>;
type Place={id:string;name:string;place:{address:string}};
type Category={id:string;label:string};
type Settings={
  profile:Fields;address:Fields;
  visibility:Record<string,boolean|number|string[]>;
  places:Place[];
  categories?:{revision:number;selected:Category[];available:Category[]};
};

export function MobileProfile({role,user,initial,close,base='',onSaved}:{role:Role;user:string;initial:Area;close:()=>void;base?:string;onSaved?:()=>void}){
  const seller=role==='seller';
  const [page,setPage]=useState<Area>(initial);
  const [settings,setSettings]=useState<Settings>();
  const [error,setError]=useState('');
  const [busy,setBusy]=useState(false);
  const [message,setMessage]=useState('');
  const [remove,setRemove]=useState('');
  async function load(signal?:AbortSignal){
    const reply=await fetch(base+'api/settings?role='+role,{signal,cache:'no-store'});
    if(!reply.ok)throw Error();
    setSettings(await reply.json());
  }
  useEffect(()=>{
    const controller=new AbortController();
    load(controller.signal).catch(()=>{if(!controller.signal.aborted)setError('Could not load your profile. Reopen it to try again.')});
    return ()=>controller.abort();
  },[]);
  function go(next:Area){
    setError('');setMessage('');setRemove('');setPage(next);
  }
  async function save(values:object,revision:number,placeId?:string){
    if(busy)return;
    setBusy(true);setError('');setMessage('');
    try{
      const payload=placeId?{user,name:'saved_places',args:{p_action:'remove',p_input:{id:placeId}}}:
        {values,revision,action:page,key:crypto.randomUUID()};
      const response=await fetch(base+(placeId?'rpc':'api/settings?role='+role),{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)});
      if(response.status===409){setError('Your settings changed elsewhere. Reopen this screen before saving.');return}
      if(!response.ok)throw Error();
      await load();setRemove('');
      window.dispatchEvent(new Event('hocalist-profile-changed'));
      onSaved?.();
      setMessage(placeId?'Saved place removed.':'Changes saved.');
    }catch{setError('Could not confirm the change. Check your settings and try again.')}
    finally{setBusy(false)}
  }
  if(!settings)return error?<p role="alert">{error}</p>:<p role="status">Loading your profile…</p>;
  const {profile,address,visibility,places,categories}=settings;
  const fields=(data:Fields,name:string,label:string,required=false,max=150)=>
    <label>{label}<input name={name} required={required} maxLength={max} defaultValue={String(data[name]??'')}/></label>;
  const visibilityFields=seller?{show_about:'Business description',show_area:'Service area',show_business_address:'Business address',show_phone:'Phone number',show_email:'Email address'}:
    {is_public:'Public profile',show_display_name:'Display name',show_area:'General area',show_categories:'Categories'};
  const menu:Partial<Record<Area,string>>={profile:'Profile details',address:seller?'Business address':'Home address',places:'Saved places',visibility:'Profile visibility',...(seller?{categories:'Categories'}:{})};
  function submit(event:React.FormEvent<HTMLFormElement>){
    event.preventDefault();
    const data=new FormData(event.currentTarget);
    if(page==='visibility'){
      const flags=Object.fromEntries(Object.keys(visibilityFields).map(k=>[k,data.has(k)]));
      void save(seller?{...flags,location_ids:data.getAll('locations')}:flags,Number(visibility.revision));
      return;
    }
    if(page==='categories'&&categories){
      void save({ids:data.getAll('ids')},categories.revision);
      return;
    }
    const values:Fields=Object.fromEntries([...data].map(([key,value])=>[key,String(value).trim()||null]));
    if(page==='profile'&&seller)values.service_radius_miles=values.service_radius_miles===null?null:Number(values.service_radius_miles);
    void save(values,Number((page==='address'?address:profile).revision));
  }
  return <div className="mobile-profile">
    {initial==='profile'&&<>
      <article><h3>{profile.display_name}</h3>
        <ProfilePhoto role={role} onSaved={()=>{onSaved?.();window.dispatchEvent(new Event('hocalist-profile-changed'))}}/>
      </article>
      <nav aria-label="Profile settings">
        {Object.entries(menu).map(([key,label])=><button key={key} type="button" disabled={busy} aria-pressed={page===key}
          onClick={()=>go(key as Area)}>{label}</button>)}
      </nav>
      <VehicleDetails role={role}/>
      {seller&&<SellerVerification/>}
      <TrustedContacts/>
      <AccountTools/>
    </>}
    {page==='address'&&!address.revision?<p>Your address is unavailable. Contact Hocalist support to restore it.</p>:page==='places'?<>
      {places.length===0&&<p>Addresses you save when posting a request will appear here.</p>}
      {places.map(p=><article key={p.id}><h3>{p.name}</h3><p>{p.place.address}</p>
        {remove===p.id?<><button className="button secondary" disabled={busy} onClick={()=>save({},0,p.id)}>Confirm removal</button>
          <button className="text-link" disabled={busy} onClick={()=>setRemove('')}>Keep place</button></>:
          <button className="dashboard-close" disabled={busy} onClick={()=>setRemove(p.id)}>Remove place</button>}
      </article>)}
    </>:<form className="dashboard-editor" onSubmit={submit} key={page}>
      <fieldset disabled={busy}>
        {page==='profile'&&<>
          {fields(profile,'display_name','Display name',true,100)}
          {fields(profile,'area_label',seller?'Service area':'General area',false,200)}
          {seller&&<label>Service radius (miles)<input type="number" min="1" max="500" name="service_radius_miles" defaultValue={String(profile.service_radius_miles??'')}/></label>}
          <label>About you<textarea name="profile_note" maxLength={2000} rows={3} defaultValue={String(profile.profile_note??'')}/></label>
          {fields(profile,'preferred_meetup_type','Meeting preference',false,100)}
          {seller&&fields(profile,'pickup_availability','Availability',false,500)}
        </>}
        {page==='address'&&<>
          <p>{seller?'Manage the address for your business. Choose what buyers can see under Profile visibility.':'Use this address when posting requests. Sellers see your general area.'}</p>
          {fields(address,'address_line1','Street address',true,300)}
          {fields(address,'address_line2','Apartment or suite (optional)',false,300)}
          {fields(address,'city','City',true)}
          {fields(address,'region','State or region',true)}
          {fields(address,'postal_code','ZIP or postal code',true,40)}
          <label>Country code<input required name="country_code" pattern="[A-Za-z]{2}" maxLength={2} defaultValue={String(address.country_code??'US')}/></label>
        </>}
        {page==='visibility'&&<>
          <p>Choose what others can see on your public profile.</p>
          {Object.entries(visibilityFields).map(([name,label])=><label key={name}>
            <input type="checkbox" name={name} defaultChecked={visibility[name]===true}/>{label}</label>)}
          {seller&&places.map(p=><label key={p.id}><input type="checkbox" name="locations" value={p.id}
            defaultChecked={(visibility.location_ids as string[]).includes(p.id)}/>{p.name}</label>)}
        </>}
        {page==='categories'&&categories?.available.map(c=><label key={c.id}>
          <input type="checkbox" name="ids" value={c.id} defaultChecked={categories.selected.some(v=>v.id===c.id)}/>{c.label}</label>)}
      </fieldset>
      <button className="button primary" disabled={busy}>{busy?'Saving…':'Save changes'}</button>
    </form>}
    {error&&<p role="alert">{error}</p>}
    {message&&<p role="status">{message}</p>}
    {initial==='address'&&message&&<button className="button secondary" onClick={close}>Return to request</button>}
  </div>;
}
