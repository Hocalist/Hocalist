import { callRpc, HOCALIST_SCHEMA, type SiteConfig } from './website-session';
import { record, type DashboardRole } from './marketplace-dashboard';
// Account settings are scoped to the signed-in role. The browser never chooses the owner.
const addressFields=['address_line1','address_line2','city','region','postal_code','country_code'];
const profileFields=['display_name','area_label','profile_note','preferred_meetup_type'];
const pick=(row: Record<string, unknown>,keys: string[])=>Object.fromEntries(keys.filter(key=>Object.hasOwn(row,key)).map(key=>[key,row[key]]));
const fail=(status: number)=>({status,ok:false as const});
export async function settings(config: SiteConfig, token: string, account: { id: string; role: DashboardRole; member: string }, change: Record<string, unknown> | null){
  const {id,role,member}=account;
  const seller=role==='seller';
  const call = async (name: string, args: Record<string, unknown> = {}) => {
    const result = await callRpc(config, token, name, args);
    return result.ok ? {status: 200, data: result.data} : {status: result.status, data: null, message: result.message};
  };
  const read = async (path: string) => {
    const response = await fetch(config.url + '/rest/v1' + path, {
      headers: { apikey: config.anonKey, Authorization: 'Bearer ' + token, 'Accept-Profile': HOCALIST_SCHEMA },
      cache: 'no-store', signal: AbortSignal.timeout(10000),
    });
    return {status: response.status, data: response.ok ? await response.json() : null};
  };
  if(!change){
    const [profile,address,visibility,places,categories]=await Promise.all([
      read('/role_profiles?select=display_name,area_label,profile_note,preferred_meetup_type,service_radius_miles,pickup_availability,revision&membership_id=eq.'+member),
      seller?call('business_address'):read('/profile_contacts?select=revision,address_line1,address_line2,city,region,postal_code,country_code&user_id=eq.'+id),
      call(seller?'seller_profile_visibility':'buyer_public_profile_consent_json'),
      call('saved_places',{p_action:'list'}),
      seller?call('seller_profile_categories'):null
    ]);
    if([profile,address,visibility,places,categories].some(r=>r&&r.status!==200)||!profile.data?.[0])return fail(503);
    const source=record(seller?address.data:address.data?.[0]);
    if(seller&&source?.user_id!==id)return fail(503);
    return {ok:true as const,profile:profile.data[0],address:source ? pick(source,[...addressFields,'revision']) : {},
      visibility:visibility.data,places:places.data,categories:categories?.data};
  }
  const {action,revision,key}=change; const values=record(change.values);
  if(!values||typeof key!=='string'||key.length>100||!key)return fail(400);
  const input={expected_revision:revision};
  let response;
  if(action==='profile'){
    const fields=seller?[...profileFields,'service_radius_miles','pickup_availability']:profileFields;
    response=await call('account_command',{p_operation:'profile.update',p_key:key,p_input:{...input,profile_id:member,...pick(values,fields)}});
  }else if(action==='address'){
    const update={...input,...pick(values,addressFields)};
    response=seller?await call('business_address',{p_key:key,p_input:update}):
      await call('account_command',{p_operation:'contact.update',p_key:key,p_input:update});
  }else if(action==='visibility'){
    const fields=seller?['show_about','show_area','show_business_address','show_phone','show_email','location_ids']:
      ['is_public','show_display_name','show_area','show_categories'];
    response=seller?await call('seller_profile_visibility',{p_input:{revision,...pick(values,fields)}}):
      await call('buyer_public_profile_consent_set',{p_key:key,p_input:pick(values,fields)});
  }else if(action==='categories'&&seller){
    response=await call('profile_categories_update',{p_key:key,p_expected_revision:revision,p_category_ids:values.ids});
  }else return fail(403);
  if(response.status!==200)return fail(response.message?.includes('revision')||response.message?.includes('Reload')?409:400);
  return {ok:true as const};
}



