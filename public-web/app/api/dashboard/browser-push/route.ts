import { cookies } from 'next/headers';
import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

export async function POST(request:Request) {
  const maxBytes=5000;
  const guard=guardMutation(request,{policy:'session',maxBytes});
  if(!guard.ok)return guardFailure(guard);
  const input=await readBoundedJson(request,maxBytes);
  const data=input.ok?record(input.body):null;
  const fail=(status:number)=>({ok:false as const,status});
  if(!data)return Response.json(fail(400),{status:400,headers:dashboardCache});
  return dashboardSession(async (config,token)=>{
    const access=await dashboardAccess(config,token);
    if(!access.ok)return access;
    if(data.user!==access.userId)return fail(403);
    const store=await cookies();
    const name='hocalist_browser_alert';
    const id=uuidHint(store.get(name)?.value);
    const publicKey=process.env.HOCALIST_VAPID_PUBLIC;
    const available=process.env.HOCALIST_BROWSER_PUSH_ENABLED==='true' && !!publicKey;
    if(data.action==='status')return {ok:true as const,available,enabled:!!id,publicKey:available?publicKey:null};
    if(data.action==='remove') {
      if(id) {
        const result=await callRpc(config,token,'browser_alert_remove',{p_id:id});
        if(!result.ok)return fail(503);
        store.delete(name);
      }
      return {ok:true as const};
    }
    if(!available || data.action!=='subscribe')return fail(403);
    const subscription=record(data.subscription),keys=record(subscription?.keys);
    if(!subscription || !keys || typeof subscription.endpoint!=='string' || typeof keys.p256dh!=='string' ||
        typeof keys.auth!=='string' || keys.p256dh.length!==87 || keys.auth.length!==22)return fail(400);
    const result=await callRpc(config,token,'browser_alert_set',{p_endpoint:subscription.endpoint,p_key:keys.p256dh,p_auth:keys.auth});
    const saved=result.ok?uuidHint(result.data):null;
    if(!saved)return fail(409);
    if(id && id!==saved)await callRpc(config,token,'browser_alert_remove',{p_id:id});
    store.set(name,saved,{httpOnly:true,sameSite:'lax',secure:process.env.NODE_ENV==='production',path:'/',maxAge:2592000});
    return {ok:true as const};
  });
}
