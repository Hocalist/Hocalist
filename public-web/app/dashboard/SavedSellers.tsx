'use client';

import { useEffect, useRef, useState } from 'react';
import { privatePhotoPath } from './ProfilePhoto';

type Seller = { id: string; profile: string; name: string; avatar: string | null;
  lastPurchase: string | null; purchaseKind: string | null };

export async function changeSavedSeller(action: 'save' | 'remove', id: string) {
  const response = await fetch('/api/dashboard/saved-sellers', { method: 'POST',
    headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ action, id }) });
  if (!response.ok) throw new Error('Could not update saved sellers.');
}

export default function SavedSellers() {
  const [sellers, setSellers] = useState<Seller[]>([]);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [selected, setSelected] = useState<Seller | null>(null);
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const controller = new AbortController();
    fetch('/api/dashboard/saved-sellers', { cache: 'no-store', signal: controller.signal }).then(async response => {
      if (!response.ok) throw new Error('unavailable');
      const data = await response.json();
      if (!controller.signal.aborted) setSellers(data.items);
    }).catch(() => { if (!controller.signal.aborted) setError('Saved sellers are temporarily unavailable.'); })
      .finally(() => { if (!controller.signal.aborted) setLoading(false); });
    return () => controller.abort();
  }, []);

  function open(seller: Seller | null) {
    setError('');
    setSelected(seller);
    if (!dialog.current?.open) dialog.current?.showModal();
  }

  async function unsave(seller: Seller) {
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      await changeSavedSeller('remove', seller.id);
      setSellers(current => current.filter(item => item.id !== seller.id));
      dialog.current?.close();
    } catch { setError('Could not remove this seller. Try again.'); }
    finally { setBusy(false); }
  }

  function tiles(items: Seller[]) {
    return <div className="dashboard-saved-tiles">{items.map(seller => <button key={seller.id} type="button"
      onClick={() => open(seller)}>
      {seller.avatar ? <img src={privatePhotoPath(seller.avatar)} alt="" /> :
        <span aria-hidden="true">{seller.name[0]}</span>}
      {seller.name}
    </button>)}</div>;
  }

  return <section className="dashboard-card dashboard-overview-panel" aria-label="Saved sellers">
    <div className="dashboard-photo-modal-head">
      <h2>Saved sellers</h2>
      {sellers.length > 0 && <button type="button" className="button secondary" onClick={() => open(null)}>View all</button>}
    </div>
    {error && <p role="alert">{error}</p>}
    {loading ? <p>Loading saved sellers…</p> : sellers.length ? tiles(sellers.slice(0, 2)) :
      !error && <p>Save a seller from Offer details to see them here.</p>}
    <dialog className="dashboard-photo-modal" ref={dialog} aria-label={selected?.name ?? 'Saved sellers'}>
      <header className="dashboard-photo-modal-head"><h2>{selected?.name ?? 'Saved sellers'}</h2>
        <button type="button" className="button secondary" onClick={() => dialog.current?.close()}>Close</button>
      </header>
      {error && <p role="alert">{error}</p>}
      {!selected ? tiles(sellers) : <>
        {selected.avatar && <img className="dashboard-avatar" src={privatePhotoPath(selected.avatar)} alt="" />}
        <h3>Last purchase</h3>
        <p>{selected.lastPurchase ?? 'No confirmed purchases from this seller yet.'}</p>
        {selected.purchaseKind && <p>{selected.purchaseKind === 'service' ? 'Service' : 'Product'}</p>}
        <div className="dashboard-row-actions">
          <a className="button secondary" href={'/store/' + selected.profile}>View store</a>
          <button className="button secondary" type="button" disabled={busy} onClick={() => void unsave(selected)}>Unsave seller</button>
        </div>
      </>}
    </dialog>
  </section>;
}
