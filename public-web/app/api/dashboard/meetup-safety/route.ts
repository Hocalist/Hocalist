import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc, type SiteConfig } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

const fail = (status:number) => ({ok:false as const,status});

async function safety(config:SiteConfig,token:string,data:Record<string,unknown>) {
  const access = await dashboardAccess(config,token);
  if (!access.ok) return access;
  const user = access.userId;
  if (data.user !== undefined && data.user !== user) return fail(403);
  const id = uuidHint(data.id);
  const action = data.action;
  const rpc = async (name:string,params:Record<string,unknown>={})=>{
    const result = await callRpc(config,token,name,params);
    if (!result.ok) return fail(result.status===401 ? 401 : result.status===403 ? 403 : 409);
    return {ok:true as const, data:result.data};
  };
  if (action==='settings') {
    const [contacts,shares] = await Promise.all([rpc('trusted_meetup_settings'),rpc('meetup_active_live_shares')]);
    if (!contacts.ok && !shares.ok) return contacts;
    return {ok:true as const,user,contacts:contacts.ok?contacts.data:null,shares:shares.ok?shares.data:[]};
  }
  if (action==='username' || action==='lookup' || action==='invite') {
    const username = typeof data.username==='string' ? data.username.trim().replace(/^@/,'').toLowerCase() : '';
    if (!/^[a-z0-9_]{3,24}$/.test(username)) return fail(400);
    if (action==='invite') return id ? rpc('trusted_meetup_invite_username',{p_username:username,p_contact:id}) : fail(400);
    return rpc('trusted_meetup_'+action,{p_username:username});
  }
  if (action==='allow' || action==='enable') {
    if (typeof data.enabled !== 'boolean') return fail(400);
    return action==='allow' ? rpc('trusted_meetup_allow_invites',{p_allowed:data.enabled}) :
      rpc('trusted_meetup_enable',{p_enabled:data.enabled});
  }
  if (action==='contact') {
    if (!id || !['accept','remove','report'].includes(String(data.choice))) return fail(400);
    const mine = data.outgoing===true;
    return rpc('trusted_meetup_contact_action',{p_owner:mine?user:id,p_contact:mine?id:user,p_action:data.choice});
  }
  if (!id) return fail(400);
  if (action==='alertDetails') return rpc('trusted_meetup_alert_detail',{p_alert:id});
  if (action==='acknowledge') return rpc('trusted_meetup_ack',{p_alert:id});
  if (action==='stopAlert') return rpc('trusted_meetup_stop',{p_alert:id});
  if (action==='stopShare') return rpc('meetup_share_stop',{p_meeting:id});
  if (action==='position' || action==='alertPosition') {
    const {latitude,longitude} = data;
    if (data.user!==user || typeof latitude!=='number' || typeof longitude!=='number' ||
        Math.abs(latitude)>90 || Math.abs(longitude)>180) return fail(400);
    const point = {p_lat:latitude,p_lon:longitude};
    return action==='position' ? rpc('meetup_share_position',{...point,p_id:id}) :
      rpc('trusted_meetup_position',{...point,p_alert:id});
  }
  if (!['status','share','alert'].includes(String(action))) return fail(400);
  const detail = await rpc('meeting_detail',{p_meeting:id});
  const meeting = detail.ok ? record(detail.data) : null;
  if (!meeting || meeting.id!==id || ![meeting.buyer_user_id,meeting.seller_user_id].includes(user)) return fail(403);
  if (action==='status') {
    const [active,windows] = await Promise.all([rpc('meetup_share_active',{p_meeting:id}),rpc('trusted_meetup_windows')]);
    const info = windows.ok ? record(windows.data) : null;
    return {ok:true as const,user,active:active.ok && active.data===true,
      alert:info?.enabled===true && Array.isArray(info.windows) && info.windows.some(row=>row.meeting===id &&
        Date.parse(row.start)<=Date.now() && Date.parse(row.end)>Date.now())};
  }
  if (data.user!==user) return fail(403);
  if (action==='alert') return rpc('trusted_meetup_activate',{p_meeting:id});
  if (typeof data.live!=='boolean') return fail(400);
  return rpc('meetup_share_create',{p_meeting:id,p_live:data.live});
}

export async function POST(request:Request) {
  const maxBytes = 4096;
  const guard = guardMutation(request,{policy:'session',maxBytes});
  if (!guard.ok) return guardFailure(guard);
  const input = await readBoundedJson(request,maxBytes);
  const data = input.ok ? record(input.body) : null;
  if (!data) return Response.json(fail(400),{status:400,headers:dashboardCache});
  return dashboardSession((config,token)=>safety(config,token,data));
}
