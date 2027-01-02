import { useEffect, useState } from 'react';
import { BuyerStore, shop } from './BuyerStore';

type Topic = { id:string;label: string; activity: string; price: string | null };
type Seller = {id:string;seller:string;name:string;title:string;price:string;area:string};

export default function BuyerTrends() {
  const [topics, setTopics] = useState<Topic[] | null>(null);
  const [error, setError] = useState(false);
  const [sellers,setSellers]=useState<Seller[]>();
  const [selected,setSelected]=useState<Seller>();
  const [busy,setBusy]=useState(false);
  useEffect(() => {
    const controller = new AbortController();
    fetch('/api/dashboard/trends', { cache: 'no-store', signal: controller.signal })
      .then(async response => {
        if (!response.ok) throw new Error('Trends unavailable');
        const data = await response.json();
        if (!controller.signal.aborted) setTopics(data.topics);
      }).catch(() => { if (!controller.signal.aborted) setError(true); });
    return () => controller.abort();
  }, []);
  if (error) return <p role="alert">Could not load Hocatrends. Close and reopen to retry.</p>;
  if (selected) return <><button className="button secondary" onClick={()=>setSelected(undefined)}>Back to sellers</button>
    <h3>{selected.name}</h3><BuyerStore id={selected.seller} listing={selected.id}/></>;
  if (sellers) return <><button className="button secondary" onClick={()=>setSellers(undefined)}>Back to trends</button>
    {!sellers.length && <p>No available sellers for this topic.</p>}
    {sellers.map(seller=><article key={seller.id}><h3>{seller.name}</h3>
      <p>{seller.title} · {seller.price} {seller.area}</p>
      <button className="button secondary" onClick={()=>setSelected(seller)}>View listing</button>
    </article>)}</>;
  if (!topics) return <p role="status">Loading Hocatrends…</p>;
  if (!topics.length) return <p>No trending topics yet.</p>;
  return <>{topics.map((topic, index) => <article key={index}>
    <h3>{topic.label}</h3><p>{[topic.activity, topic.price].filter(Boolean).join(' · ')}</p>
    <button className="button secondary" disabled={busy} onClick={async()=>{
      setBusy(true);
      try {setSellers((await shop('topic',{id:topic.id})).items)}
      catch {setError(true)}
      finally {setBusy(false)}
    }}>View sellers</button>
  </article>)}</>;
}
