import { dashboardSession, dashboardCache } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc, type SiteConfig } from '../../../lib/website-session';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';
import { uuidHint } from '../../../lib/website-rules';

const fail=(status:number)=>({ok:false as const,status});

async function shopping(config:SiteConfig,token:string,input:Record<string,unknown>) {
  const access=await dashboardAccess(config,token);
  if (!access.ok) return access;
  if (!access.memberships.buyer) return fail(403);
  const id=uuidHint(input.id);
  const action=input.action;
  const rpc=(name:string,args:Record<string,unknown>={})=>callRpc(config,token,name,args);
  if (action==='saved') {
    const saved=await rpc('marketplace_saved_items');
    const rows=saved.ok?record(saved.data)?.items:null;
    if(!Array.isArray(rows))return fail(503);
    const items=await Promise.all(rows.filter(r=>r.item_type==='store_listing'&&uuidHint(r.item_id)).map(async r=>{
      const result=await rpc('marketplace_store_listing',{p_listing:r.item_id});
      const item=result.ok?record(result.data):null;
      return item && item.id===r.item_id ? {id:r.item_id,title:item.title,price:item.price_label,seller:item.seller_profile_id} :
        {id:r.item_id,title:'Listing unavailable'};
    }));
    return {ok:true as const,items};
  }
  if (!id) return fail(400);
  if (action==='store' || action==='topic') {
    const result=action==='store' ? await rpc('marketplace_public_store_listings',{p_seller_profile:id}) :
      await rpc('hocatrends_topic_sellers',{p_topic:id});
    const rows=result.ok?record(result.data)?.items:null;
    if (!Array.isArray(rows)) return fail(503);
    const items=rows.flatMap<Record<string,unknown>>(row=>{
      const item=record(row);
      if(!item || !uuidHint(item.seller_profile_id))return [];
      if(action==='topic')return uuidHint(item.listing_id)?[{id:item.listing_id,seller:item.seller_profile_id,
        name:item.display_name,title:item.listing_title,price:item.price_label,area:item.area_label}]:[];
      return item.seller_profile_id===id&&uuidHint(item.id)?[{id:item.id,title:item.title,price:item.price_label,
        description:item.description,photos:Array.isArray(item.image_media_ids)?item.image_media_ids.filter(uuidHint):[]}]:[];
    });
    return {ok:true as const,items};
  }
  if (action==='save' && typeof input.saved==='boolean') {
    const result=await rpc('marketplace_saved_set',{p_type:'store_listing',p_item:id,p_saved:input.saved,p_key:crypto.randomUUID()});
    const data=result.ok?record(result.data):null;
    return data?.saved===input.saved && data.item_id===id?{ok:true as const}:fail(409);
  }
  if(action==='report' && ['seller','listing'].includes(String(input.kind))) {
    const result=await rpc('store_buyer_action',{p_listing:id,p_action:'report_'+input.kind});
    return result.ok?{ok:true as const}:fail(result.status===403?403:409);
  }
  return fail(400);
}

export async function POST(request:Request) {
  const maxBytes=4096;
  const guard=guardMutation(request,{policy:'session',maxBytes});
  if(!guard.ok)return guardFailure(guard);
  const input=await readBoundedJson(request,maxBytes);
  const data=input.ok?record(input.body):null;
  if(!data)return Response.json(fail(400),{status:400,headers:dashboardCache});
  return dashboardSession((config,token)=>shopping(config,token,data));
}
