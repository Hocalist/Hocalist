import { cookies } from 'next/headers';
import { NextResponse } from 'next/server';
import { dashboardSession, sessionBeforeAgreement, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, dashboardPage, dashboardQuery, record, type DashboardRole } from '../../../lib/marketplace-dashboard';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { callRpc, HOCALIST_SCHEMA, type SiteConfig } from '../../../lib/website-session';
import { firstLoginAgreement } from '../../../lib/first-login';
import { agreementSections, agreementVersion } from '../../../lib/agreement-policy';
import { permittedMobileOperation } from '../../../lib/mobile-operations';
import { settings } from '../../../lib/mobile-settings';
import { uuidHint } from '../../../lib/website-rules';
import { POST as acceptAgreement } from '../../../api/dashboard/agreement/route';
import { POST as createProfile } from '../../../api/dashboard/onboard/route';

const failure = (status: number) => ({ok: false as const, status});
const invalid = (status: number) => Response.json(failure(status), { status, headers: dashboardCache });
const roleCookie = 'hocalist_dashboard_role';

// Postgres TIME may include fractional seconds. Flutter displays minutes and
// accepts HH:mm:ss, while schedule_instant retains the exact time for ordering.
function mobileMeeting(row: unknown) {
  const meeting = record(row);
  if (!meeting) return;
  const schedules = [meeting.accepted_schedule, meeting.pending_schedule,
    ...(Array.isArray(meeting.revisions) ? meeting.revisions : [])];
  for (const value of schedules) {
    const schedule = record(value);
    if (schedule && typeof schedule.schedule_time === 'string') {
      schedule.schedule_time = schedule.schedule_time.replace(/^(\d{2}:\d{2}:\d{2})\.\d{1,6}$/, '$1');
    }
  }
}
const options = { httpOnly: true, secure: process.env.NODE_ENV === 'production', sameSite: 'lax' as const, path: '/dashboard/mobile' };

async function account(config: SiteConfig, token: string, roleHint?: string | null) {
  const access = await dashboardAccess(config, token);
  if (!access.ok) return access;
  const store = await cookies();
  const requested = roleHint ?? store.get(roleCookie)?.value;
  const role: DashboardRole = requested === 'seller' && access.memberships.seller ? 'seller' :
    requested === 'buyer' && access.memberships.buyer ? 'buyer' : access.roles[0];
  return {ok: true as const, id: access.userId, role, member: access.memberships[role]!};
}

async function session(config: SiteConfig, token: string, roleHint: string | null) {
  const receipt = await firstLoginAgreement(config, token, false);
  if (!receipt.ok) return receipt;
  if (!receipt.accepted) return {ok: true as const, id: receipt.id, role: null, gate: 'agreement'};
  const current = await account(config, token, roleHint);
  if (!current.ok) {
    if (!current.setupRequired) return current;
    return {ok: true as const, id: receipt.id, role: null, gate: 'setup'};
  }
  const query = new URLSearchParams({select:'display_name',membership_id:'eq.'+current.member,limit:'1'});
  const reply = await fetch(config.url+'/rest/v1/role_profiles?'+query, {
    headers:{apikey:config.anonKey, Authorization:'Bearer '+token, 'Accept-Profile':HOCALIST_SCHEMA},
    cache:'no-store',signal:AbortSignal.timeout(10000),
  });
  if (!reply.ok) return failure(503);
  const profile = record((await reply.json())[0]);
  if (!profile) return failure(503);
  const store = await cookies();
  store.set(roleCookie,current.role,options);
  return {ok:true as const,id:current.id,role:current.role,membership:current.member,name:profile.display_name};
}

export async function GET(request: Request) {
  const url = new URL(request.url);
  const path = url.pathname.slice('/dashboard/mobile/'.length);
  const role = url.searchParams.get('role');
  if (path === 'session') return sessionBeforeAgreement((config,token) => session(config,token,role));
  return dashboardSession(async (config,token) => {
    const current = await account(config,token,role);
    if (!current.ok) return current;
    if (path === 'api/settings') return settings(config,token,current,null);
    const sections: Record<string,string> = {'api/leads-list':'leads','api/offers-list':'offers','api/listings-list':'store'};
    const section = path === 'api/search' ? url.searchParams.get('section') : sections[path];
    if (!section || !['offers','meetups',...(current.role==='seller' ? ['leads','store'] : ['requests'])].includes(section)) {
      return failure(403);
    }
    const query = dashboardQuery(new URLSearchParams({role:current.role,section}));
    if (!query) return failure(400);
    const page = await dashboardPage(config,token,query);
    if (!page.ok || path !== 'api/search') return page;
    return {ok:true as const,entries:page.entries.map(({id,title,partyName,location,price,status,requestId,description,detail})=>({
      id,title,partyName,location:section==='leads'?detail:location,price,status,requestId,description,
    }))};
  });
}

export async function POST(request: Request) {
  const url = new URL(request.url);
  const path = url.pathname.slice('/dashboard/mobile/'.length);
  if (path === 'onboard') return createProfile(request);
  if (path === 'agreement') {
    const store = await cookies();
    const check = await sessionBeforeAgreement(async (config,token) => {
      const receipt = await firstLoginAgreement(config,token,false);
      if (!receipt.ok) return receipt;
      const opened = agreementSections.every(slug => store.get('read-'+slug)?.value === receipt.id+'-'+agreementVersion);
      return opened ? {ok:true as const} : failure(400);
    });
    if (!check.ok) return check;
    const result = await acceptAgreement(request);
    if (result.ok) for (const slug of agreementSections) store.set('read-'+slug,'',{...options,maxAge:0});
    return result;
  }
  const guard = guardMutation(request,{policy:'session',maxBytes:16384});
  if (!guard.ok) return guardFailure(guard);
  const parsed = await readBoundedJson(request,16384);
  if (!parsed.ok) return invalid(parsed.status);
  const data = record(parsed.body);
  if (!data) return invalid(400);
  if (path === 'policy-opened') {
    return sessionBeforeAgreement(async (config,token) => {
      if (data.version !== agreementVersion || !agreementSections.some(slug => slug === data.slug)) return failure(400);
      const receipt = await firstLoginAgreement(config,token,false);
      if (!receipt.ok) return receipt;
      const store = await cookies();
      store.set('read-'+data.slug,receipt.id+'-'+agreementVersion,{...options,maxAge:1800});
      return {ok:true as const};
    });
  }
  const result = await dashboardSession(async (config,token) => {
    const current = await account(config,token,url.searchParams.get('role'));
    if (!current.ok) return current;
    if (path === 'api/settings') return settings(config,token,current,data);
    if (path === 'api/visibility') {
      if (current.role !== 'seller' || (data.enabled !== undefined && typeof data.enabled !== 'boolean')) return failure(403);
      const visibility = await callRpc(config,token,'store_search_preference',{p_enabled:data.enabled??null});
      if (!visibility.ok) return failure(visibility.status||503);
      const value = record(visibility.data);
      return value && uuidHint(value.profile) === current.member ?
        {ok:true as const,profile:current.member,enabled:value.enabled===true,eligible:value.eligible===true} : failure(503);
    }
    if (path === 'api/storefront' && current.role === 'buyer') {
      const seller = uuidHint(data.id);
      if (!seller) return failure(400);
      const response = await callRpc(config,token,'marketplace_public_store_listings',{p_seller_profile:seller,p_limit:50});
      const rows = response.ok ? record(response.data)?.items : null;
      if (!Array.isArray(rows)) return failure(404);
      return {ok:true as const,items:rows.map(row=>({id:row.id,title:row.title,description:row.description,
        price:row.price_label,photos:row.image_media_ids||[]}))};
    }
    if (path === 'api/saved' && current.role === 'buyer') {
      const saved = await callRpc(config,token,'marketplace_saved_items');
      const rows = saved.ok ? record(saved.data)?.items : null;
      if (!Array.isArray(rows)) return failure(503);
      const items = await Promise.all(rows.filter(row=>row.item_type==='store_listing').map(async row=>{
        const response = await callRpc(config,token,'marketplace_store_listing',{p_listing:row.item_id});
        const listing = response.ok ? record(response.data) : null;
        return listing ? {id:row.item_id,title:listing.title,seller:listing.seller_profile_id,price:listing.price_label} :
          {id:row.item_id,title:'Listing unavailable'};
      }));
      return {ok:true as const,items};
    }
    const args = record(data.args);
    if (path !== 'rpc' || data.user !== current.id || typeof data.name !== 'string' || !args ||
        !permittedMobileOperation(current.role,data.name,args)) return failure(403);
    const response = await callRpc(config,token,data.name,args);
    if (!response.ok) return {ok:false as const,status:response.status||503,code:response.code,message:response.message};
    if (data.name === 'meeting_detail') mobileMeeting(response.data);
    if (data.name === 'meeting_list') {
      const items = record(response.data)?.items;
      if (Array.isArray(items)) items.forEach(mobileMeeting);
    }
    return {ok:true as const,data:response.data};
  });
  if (path !== 'rpc' || !result.ok) return result;
  const {data: value} = await result.json();
  const response = NextResponse.json(value,{headers:dashboardCache});
  for (const cookie of result.cookies.getAll()) response.cookies.set(cookie);
  return response;
}
