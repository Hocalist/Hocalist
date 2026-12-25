type Band = {upper_minor:number|null};
export type Pricing = {
  revision:number;
  contact_percent:number;
  losing_percent:number;
  fees:(Band & {free_minor:number;pro_minor:number;elite_minor:number})[];
  rewards:(Band & {winner_minor:number})[];
  plans:{plan:string;middle_discount:number;high_discount:number;complimentary_reward:number}[];
};

export function decodePricing(raw:unknown):Pricing|null {
  const data = (raw as {pricing?:Pricing})?.pricing;
  if (!data || !Number.isSafeInteger(data.revision) || data.revision<1 ||
      !Number.isInteger(data.contact_percent) || !Number.isInteger(data.losing_percent) ||
      !Array.isArray(data.plans) || !Array.isArray(data.fees) || !Array.isArray(data.rewards)) return null;
  const validBands = (rows:Band[]) => rows.length>0 && rows.every((row,i)=>
    row && (i===rows.length-1 ? row.upper_minor===null :
      Number.isSafeInteger(row.upper_minor) && (row.upper_minor ?? 0)>(rows[i-1]?.upper_minor ?? 0)));
  if (!validBands(data.fees) || !validBands(data.rewards) ||
      !data.fees.every(row=>[row.free_minor,row.pro_minor,row.elite_minor].every(Number.isSafeInteger)) ||
      !data.rewards.every(row=>Number.isFinite(row.winner_minor)) ||
      data.plans.length!==3 || !["free","pro","elite"].every(plan=>data.plans.some(row=>
        row?.plan===plan && [row.middle_discount,row.high_discount,row.complimentary_reward].every(Number.isFinite)))) return null;
  return data;
}

