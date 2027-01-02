import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc, callBillingFunction, type SiteConfig } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

const fail=(status:number)=>({ok:false as const,status});

async function account(config:SiteConfig,token:string,input:Record<string,unknown>) {
  const access=await dashboardAccess(config,token);
  if (!access.ok) return access;
  const action=input.action;
  if (action!=='status' && action!=='cases' && input.user!==access.userId) return fail(403);
  const rpc=async (name:string,params:Record<string,unknown>={})=>{
    const r=await callRpc(config,token,name,params);
    return r.ok?{ok:true as const,data:r.data}:fail(r.status===401?401:r.status===403?403:409);
  };
  if (action==='cases') {
    const cursor=uuidHint(input.cursor);
    if(input.cursor && !cursor)return fail(400);
    const [cases,reasons]=await Promise.all([rpc('support_list',{p_admin:false,p_limit:30,p_cursor:cursor}),
      rpc('support_reasons',{p_include_retired:false})]);
    return cases.ok&&reasons.ok?{ok:true as const,user:access.userId,cases:cases.data,reasons:reasons.data}:fail(503);
  }
  if (action==='case') {
    const body=typeof input.body==='string'?input.body.trim():'';
    const key=uuidHint(input.key);
    if (!key || body.length<10 || body.length>4000 || typeof input.reason!=='string') return fail(400);
    return rpc('support_command',{p_operation:'create',p_key:key,p_input:{reason_code:input.reason,body}});
  }
  if (action==='export') return rpc('account_export_request',{p_key:crypto.randomUUID()});
  if (action==='download') {
    const id=uuidHint(input.id);
    return id?rpc('account_export_read',{p_request:id}):fail(400);
  }
  if (action==='cancelDeletion') {
    const id=uuidHint(input.id);
    if (!id || !Number.isSafeInteger(input.revision))return fail(400);
    return rpc('account_deletion_cancel',{p_key:crypto.randomUUID(),p_input:{request_id:id,expected_revision:input.revision}});
  }
  if (action==='deletionReview' || action==='deletionEmail') {
    const r=await callBillingFunction(config,token,'hocalist-account-deletion',{action:action==='deletionReview'?'review':'send_email'});
    if (!r.ok) return {...fail([401,403,409,429].includes(r.status)?r.status:503),active:r.code==='active_meetups'};
    return {ok:true as const,data:r.data};
  }
  if (action==='preferences') {
    const prefs=record(input.preferences);
    if(!prefs || !Number.isSafeInteger(prefs.revision) || !['offers','messages','deals','leads'].every(k=>typeof prefs[k]==='boolean'))return fail(400);
    return rpc('notification_preferences_update',{p_input:{offers:prefs.offers,messages:prefs.messages,
      deals:prefs.deals,leads:prefs.leads,expected_revision:prefs.revision}});
  }
  if (!['status','resend','phone','verify'].includes(String(action)))return fail(400);
  const auth=async(path:string,method:string,body?:object)=>fetch(config.url+'/auth/v1/'+path,{
    method,headers:{apikey:config.anonKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
    body:body?JSON.stringify(body):undefined,cache:'no-store',signal:AbortSignal.timeout(12000)
  });
  try {
    const profile=await auth('user','GET');
    if(!profile.ok)return fail(profile.status===401?401:503);
    const user=record(await profile.json());
    if(user?.id!==access.userId)return fail(403);
    if(action==='status') {
      const [lifecycle,prefs]=await Promise.all([rpc('account_lifecycle_status'),rpc('notification_preferences')]);
      return {ok:true as const,user:access.userId,email:user.email??'',emailVerified:!!user.email_confirmed_at,
        phone:user.phone??'',phoneVerified:!!user.phone_confirmed_at,
        lifecycle:lifecycle.ok?lifecycle.data:null,preferences:prefs.ok?prefs.data:null};
    }
    if(action==='resend') {
      if(!user.email||user.email_confirmed_at)return fail(409);
      const r=await auth('resend','POST',{type:'signup',email:user.email});
      return r.ok?{ok:true as const}:fail(r.status===429?429:409);
    }
    const phone=typeof input.phone==='string'?input.phone.trim():'';
    if(!/^\+[1-9][0-9]{7,14}$/.test(phone))return fail(400);
    if(action==='verify' && (typeof input.code!=='string'|| !/^\d{4,10}$/.test(input.code)))return fail(400);
    if(action==='phone' && user.phone_confirmed_at && String(user.phone).replace(/^\+/, '')===phone.slice(1)) {
      return {ok:true as const,alreadyVerified:true};
    }
    const result=action==='phone'?await auth('user','PUT',{phone}):await auth('verify','POST',{phone,token:input.code,type:'phone_change'});
    if (!result.ok) {
      if(action==='phone' && [400,409,422].includes(result.status)){
        const error=record(await result.json().catch(()=>null));
        const code=error?.error_code??error?.code;
        if(code==='phone_exists'||error?.msg==='A user with this phone number has already been registered'){
          return {...fail(409),phoneExists:true};
        }
      }
      if(action==='verify' && [400,403,422].includes(result.status))return {...fail(409),invalidCode:true};
      return fail(result.status===429?429:result.status>=500?503:409);
    }
    if(action==='verify') {
      const current=await auth('user','GET');
      const confirmed=current.ok?record(await current.json()):null;
      if(confirmed?.id!==access.userId || !confirmed.phone_confirmed_at || String(confirmed.phone).replace(/^\+/,'')!==phone.slice(1)) return fail(409);
    }
    return {ok:true as const};
  } catch {return fail(503)}
}

export async function POST(request:Request) {
  const maxBytes=18000;
  const guard=guardMutation(request,{policy:'session',maxBytes});
  if(!guard.ok)return guardFailure(guard);
  const input=await readBoundedJson(request,maxBytes);
  const data=input.ok?record(input.body):null;
  if(!data)return Response.json(fail(400),{status:400,headers:dashboardCache});
  return dashboardSession((config,token)=>account(config,token,data));
}
