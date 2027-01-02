import { cookies } from 'next/headers';
import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { callBillingFunction } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { authCookie } from '../../../lib/dashboard-auth';

export async function POST(request:Request) {
  const guard=guardMutation(request,{policy:'session',maxBytes:1024});
  if(!guard.ok)return guardFailure(guard);
  const body=await readBoundedJson(request,1024);
  const data=body.ok?record(body.body):null;
  const store=await cookies();
  const name='hocalist_deletion_link';
  const token=store.get(name)?.value;
  const fail=(status:number)=>({ok:false as const,status});
  if(!token||!/^[a-f0-9]{64}$/.test(token)||!data||!['preview','confirm'].includes(String(data.action)))
    return Response.json(fail(400),{status:400,headers:dashboardCache});
  const confirm=data.action==='confirm';
  if(confirm&&data.phrase!=='DELETE ACCOUNT')return Response.json(fail(400),{status:400,headers:dashboardCache});
  return dashboardSession(async (config,accessToken)=>{
    const access=await dashboardAccess(config,accessToken);
    if(!access.ok)return access;
    if(confirm&&data.user!==access.userId)return fail(403);
    const run=async (action:'resume_email'|'confirm')=>callBillingFunction(config,accessToken,'hocalist-account-deletion',
      {action,email_token:token,...(action==='confirm'?{phrase:data.phrase}:{})});
    const preview=await run('resume_email');
    if(!preview.ok || record(preview.data)?.ready!==true)return fail(403);
    if(!confirm) {
      const review=await callBillingFunction(config,accessToken,'hocalist-account-deletion',{action:'review'});
      if(!review.ok)return fail(503);
      return {ok:true as const,user:access.userId,review:review.data,automatic:record(preview.data)?.automatic_deletion===true};
    }
    const saved=await run('confirm');
    if(!saved.ok)return fail(409);
    const result=record(saved.data);
    if(!result?.request_id)return fail(503);
    store.set(name,'',authCookie('/api/dashboard/deletion',0));
    return {ok:true as const,renewalsStopped:result.renewals_stopped===true};
  });
}
