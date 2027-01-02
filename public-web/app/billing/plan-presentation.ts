import type {BillingEntitlement} from './SellerBillingOverview';

export function planBenefits(plan:string,entitlement?:BillingEntitlement):string[]{
 const limits=entitlement?.plans?.find(row=>row.plan_code===plan);
 const benefits=limits?[`Target up to ${limits.weekly_target_limit} weekly customers`,`List up to ${limits.store_listing_limit} products or services`]:[];
 const threshold=entitlement?.policy?.earned_pro_threshold??entitlement?.earned?.threshold;
 if(plan==='free') return [...benefits,threshold?`${threshold} PIN-confirmed sales this month unlock Pro next month`:'Earn Pro seller benefits','Seller storefront'];
 return [...benefits,plan==='elite'?'5 protected withdrawals per month':'3 protected withdrawals per month','Saved customers and private notes','Recommended leads','Get listed on Hocatrends','Invoices after offer acceptance',...(plan==='elite'?['No fee if nobody buys','Customer insights']:[])];
}

export function targetingExplanation(plan: string) {
 const intro = 'Sending an offer is free. Your first reply or confirmation uses an eligible complimentary lead or commits the fee. ';
 if (plan === 'free') return intro + 'On paid leads, the contact fee is 30%. Pay the remaining 70% only if you win.';
 const contact = plan === 'elite' ? 'Elite sellers pay the 30% contact fee only if a purchase is confirmed with any seller.' :
   'Pro sellers pay the 30% contact fee when they reply or confirm.';
 return intro + 'Up to $100, pay only if you win after your complimentary leads run out. Above $100, ' +
   contact + ' The other 70% applies only if you win. For paid offers, withdrawal protection lasts 24 hours from your first reply or confirmation, before meetup confirmation or checkout.';
}

export function isCurrentPlan(active:boolean,currentPlan:string,currentInterval:string|undefined,plan:string,interval:string):boolean{
 return active&&currentPlan===plan&&currentInterval===interval;
}
