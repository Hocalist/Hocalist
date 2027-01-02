import { useEffect, useState } from 'react';
import { MobileProfile } from './ProfileSettings';
import { SellerVerification } from './ProfileVerification';
import { PaymentLinks } from './Payments';
import LeadInsights from './LeadInsights';
import { FeedComposer, FeedThread, type Post } from './Feed';

export type Panel = 'Feed' | 'Profile' | 'Customers' | 'Account health' | 'Plans & Credits' | 'Payment links' | 'Google Search';
const base = '/dashboard/mobile/';
type Wallet = {
  scale: number; available: number; reserved: number; plan: string; remaining: number;
  weekly: { used: number; limit: number };
  plans: { plan: string; monthly_leads: number; monthly_usd: number; middle_discount: number; high_discount: number }[];
};
type Content = {
  wallet?: Wallet; customers?: { id: string; name: string; note: string }[];
  posts?: Post[];
  profile?: string; enabled?: boolean; eligible?: boolean;
};
const views = { 'Plans & Credits': 'wallet', Customers: 'customers', Feed: 'feed', 'Google Search': 'visibility' };

function Plans({ wallet }: {wallet: Wallet}) {
  const credits = (value: number) => new Intl.NumberFormat('en-US', { maximumFractionDigits: 6 }).format(value / wallet.scale);
  return <>
    <h3>Available HocaCredits</h3>
    <p>{credits(wallet.available)} HC available · {credits(wallet.reserved)} HC reserved</p>
    <p>{wallet.remaining} complimentary leads left this month · {wallet.weekly?.used} of {wallet.weekly?.limit} offers this week</p>
    <p>Complimentary leads apply to requests up to $100. On paid offers, fee protection lasts up to 24 hours after your first reply or confirmation. It ends when the meetup is confirmed or checkout begins.</p>
    {wallet.plans.map(p => <article key={p.plan}>
      <h3>{p.plan.toUpperCase()}{p.plan === wallet.plan ? ' · Current plan' : ''}</h3>
      <p>${p.monthly_usd} per month · {p.monthly_leads} complimentary leads</p>
      <p>{p.plan === 'free' ? 'Offer withdrawals unavailable' : (p.plan === 'pro' ? 3 : 5) + ' protected withdrawals per month'}</p>
      {p.plan === 'elite' && <p>Includes customer insights.</p>}
      <p>Save {p.middle_discount / 10}% with a $20–$39.99 deposit or {p.high_discount / 10}% with $40 or more on requests up to $400.</p>
    </article>)}
    <a className="sh-link" href="/billing?desktop=1">Manage plans and HocaCredits</a>
  </>;
}

export default function SellerPanels({ panel, open, score, review, user, onSignOut, onBuyer, onSaved, buyer = false }: {
  buyer?: boolean;
  panel: Panel; open: (name: Panel) => void; score?: number | null; review?: string | null;
  user?: string; onSignOut: () => void; onBuyer?: () => void; onSaved: () => void;
}) {
  const [data, setData] = useState<Content>();
  const [error, setError] = useState('');
  const [saving, setSaving] = useState(false);
  const [refresh, setRefresh] = useState(0);
  const [compose, setCompose] = useState<Post|true>();
  const [filter,setFilter] = useState('all');
  const [hidden,setHidden] = useState('');
  async function save(payload: Record<string, unknown>) {
    if (saving) return false;
    setSaving(true);
    setError('');
    try {
      const response = await fetch('/api/dashboard/seller-home', { method:'POST',
        headers:{'Content-Type':'application/json'}, body:JSON.stringify(payload) });
      if (!response.ok) {
        const result=await response.json();
        if (!result.similar || !window.confirm('This resembles a recent post. Publish it anyway?')) throw Error();
        const confirmed=await fetch('/api/dashboard/seller-home',{method:'POST',headers:{'Content-Type':'application/json'},
          body:JSON.stringify({...payload,acknowledge:true})});
        if (!confirmed.ok) throw Error();
      }
      setCompose(undefined);
      if (payload.action==='hide') setHidden(String(payload.id));
      if (payload.action==='unhide') setHidden('');
      setRefresh(n => n + 1);
      return true;
    } catch { setError('Could not save this change. Review the details and try again.'); return false; }
    finally { setSaving(false); }
  }
  async function visibility(enabled?: boolean, signal?: AbortSignal) {
    setSaving(true);
    setError('');
    try {
      const r = await fetch(base + 'api/visibility', { method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({enabled}), signal });
      if (!r.ok) throw new Error();
      setData(await r.json());
    } catch { if (!signal?.aborted) setError('Could not verify your Store visibility. Try again.'); }
    finally { if (!signal?.aborted) setSaving(false); }
  }
  useEffect(() => {
    const view = views[panel as keyof typeof views];
    if (!view) return;
    const controller = new AbortController();
    if (view === 'visibility') void visibility(undefined, controller.signal);
    else fetch('/api/dashboard/seller-home?view=' + view + (view==='feed'?'&filter='+filter:''), { signal: controller.signal, cache: 'no-store' })
      .then(async r => {
        if (r.status === 403 && panel === 'Customers') { setError('Saved customers are available on Pro and Elite.'); return; }
        if (!r.ok) throw new Error();
        setData(await r.json());
      }).catch(() => { if (!controller.signal.aborted) setError('Could not load this section. Close it and try again.'); });
    return () => controller.abort();
  }, [panel, refresh, filter]);
  if (panel === 'Profile') return <>
    {user && <MobileProfile role="seller" user={user} initial="profile" base={base} close={() => {}} onSaved={onSaved} />}
    {onBuyer && <button className="sh-link" onClick={onBuyer}>Switch to buyer</button>}
    <button className="sh-link" onClick={onSignOut}>Sign out</button>
  </>;
  if (panel === 'Account health') return <>
    <h3>{score != null ? 'Conduct score · ' + score + '/100' : 'Score unavailable'}</h3>
    <p>Only confirmed findings from the past six months affect your conduct score.</p>
    <p>Identity review · {review?.replaceAll('_', ' ') || 'Unavailable'}</p>
    <SellerVerification/>
  </>;
  if (panel === 'Payment links') return <PaymentLinks />;
  return <>
    {error && <p role="alert">{error}</p>}
    {error && panel === 'Customers' && <button className="sh-primary" onClick={() => open('Plans & Credits')}>View plans</button>}
    {!error && !data && <p role="status">Loading…</p>}
    {data?.wallet && <Plans wallet={data.wallet} />}
    {data?.customers && <>
      {!data.customers.length && <p>Bookmark a buyer after a PIN-confirmed sale to see them here.</p>}
      {data.customers.map(c => <article key={c.id}><h3>{c.name}</h3>
        <form onSubmit={event => {
          event.preventDefault();
          const note = new FormData(event.currentTarget).get('note');
          void save({ action:'customer', id:c.id, saved:true, note });
        }}>
          <label>Private notes<textarea maxLength={2000} name="note" defaultValue={c.note} /></label>
          <button className="sh-link" disabled={saving}>Save notes</button>
          <button type="button" className="sh-link" disabled={saving} onClick={() => void save({action:'customer',id:c.id,saved:false})}>Remove bookmark</button>
        </form>
        <LeadInsights id={c.id} customer onUpgrade={() => open('Plans & Credits')} />
      </article>)}
    </>}
    {data?.posts && <>
      {compose ? <FeedComposer key={compose===true?'new':compose.id} buyer={buyer} post={compose===true?undefined:compose} save={save} busy={saving} cancel={()=>setCompose(undefined)}/> :
        <><button className="sh-primary" onClick={() => setCompose(true)}>Create post</button>
        <label>Show <select value={filter} onChange={e=>setFilter(e.target.value)}>
          <option value="all">Feed</option><option value="mine">My posts</option><option value="saved">Saved posts</option>
        </select></label></>}
      {hidden && <button className="sh-link" onClick={()=>save({action:'unhide',id:hidden})}>Undo hide</button>}
      {!data.posts.length && !compose && <p>No community posts yet.</p>}
      {data.posts.map(p => <article key={p.id}><h3>{p.title || p.author}</h3>{p.title && <small>{p.author}</small>}<p>{p.body}</p>
        <FeedThread post={p} save={save} busy={saving} edit={()=>setCompose(p)}/>
        <button className="sh-link" disabled={saving} onClick={() => void save({action:'like',id:p.id,liked:!p.liked})}>
          {p.liked ? 'Unlike' : 'Like'} · {p.likes}</button>
        {p.own ? <button className="sh-link" disabled={saving} onClick={() => {
          if (window.confirm('Delete this post?')) void save({action:'delete',id:p.id});
        }}>Delete</button> : <button className="sh-link" disabled={saving} onClick={() => void save({action:p.saved?'unsave':'save',id:p.id})}>
          {p.saved ? 'Remove from saved' : 'Save'}</button>}
      </article>)}
    </>}
    {panel === 'Google Search' && data && <>
      <p>Only approved, published listings can appear in search.</p>
      <label><input type="checkbox" disabled={saving} checked={data.enabled === true} onChange={e => void visibility(e.target.checked)} /> Allow search engines to find my Store</label>
      <p role="status">{data.enabled ? data.eligible ? 'Eligible for search when published.' : 'Publish an approved listing to become eligible.' : 'Search visibility off.'}</p>
      <a href={'/store/' + data.profile} target="_blank" rel="noreferrer">Preview public Store</a>
    </>}
  </>;
}
