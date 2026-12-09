'use client';

import { useEffect, useRef, useState, type ReactNode } from 'react';
import { privatePhotoPath } from './ProfilePhoto';
import { changeSavedSeller } from './SavedSellers';

export default function OfferPhotos({ id, title, photos, price, seller, description, trigger, actions, allowSave = true }: {
  id: string;
  title: string;
  photos: string[];
  price: string | null;
  seller?: string | null;
  description?: string | null;
  trigger?: (open: () => void) => ReactNode;
  actions?: (close: () => void) => ReactNode;
  allowSave?: boolean;
}) {
  const [index, setIndex] = useState(0);
  const [enlarged, setEnlarged] = useState(false);
  const [showActions, setShowActions] = useState(false);
  const [zoom, setZoom] = useState(100);
  const [saveState, setSaveState] = useState<'idle' | 'saving' | 'saved' | 'failed'>('idle');
  const dialog = useRef<HTMLDialogElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  const enlarge = useRef<HTMLButtonElement>(null);
  const selected = Math.min(index, photos.length - 1);
  const photo = photos[selected];

  useEffect(() => {
    const viewport = stage.current;
    if (!viewport) return;
    viewport.scrollLeft = (viewport.scrollWidth - viewport.clientWidth) / 2;
    viewport.scrollTop = (viewport.scrollHeight - viewport.clientHeight) / 2;
  }, [zoom, enlarged, selected]);

  function advance(delta: number) {
    setIndex(Math.max(0, Math.min(selected + delta, photos.length - 1)));
    setZoom(100);
  }

  function back() {
    setEnlarged(false);
    setZoom(100);
    requestAnimationFrame(() => enlarge.current?.focus());
  }

  function open() {
    setIndex(0); setZoom(100); setEnlarged(false);
    setShowActions(true); dialog.current?.showModal();
  }

  return <>
    {trigger ? trigger(open) : <button type="button" className="dashboard-offer-cover" onClick={open} aria-label={'View details for ' + title}>
      {photos[0] ? <img src={privatePhotoPath(photos[0])} loading="lazy" alt="" /> : <span>No photo</span>}
      {price && <strong>{price}</strong>}
    </button>}
    <dialog className={'dashboard-photo-modal' + (enlarged ? ' is-enlarged' : '')} ref={dialog}
      aria-label={title} onClose={() => setShowActions(false)} onCancel={event => {
        if (enlarged) { event.preventDefault(); back(); }
      }}>
      <header className="dashboard-photo-modal-head">
        <h2>{title}</h2>
        <button type="button" className="button secondary"
          onClick={() => enlarged ? back() : dialog.current?.close()}>{enlarged ? 'Back to offer' : 'Close'}</button>
      </header>
      {photo && (enlarged ? <div className="dashboard-photo-stage" ref={stage} tabIndex={0}
        role="region" aria-label="Zoomed product photo">
        <img src={privatePhotoPath(photo)} alt={title + ', photo ' + (selected + 1)}
          style={{ width: zoom + '%', height: zoom + '%' }} />
      </div> : <button type="button" ref={enlarge} className="dashboard-offer-enlarge" aria-label="Enlarge product photo"
        onClick={() => { setZoom(100); setEnlarged(true); }}>
        <img src={privatePhotoPath(photo)} alt={title + ', photo ' + (selected + 1)} />
      </button>)}
      {photos.length > 1 && <div className="dashboard-photo-controls" role="group" aria-label="Offer photos">
        <button type="button" className="button secondary" disabled={selected === 0} onClick={() => advance(-1)}>Previous photo</button>
        <span role="status">{selected + 1} of {photos.length}</span>
        <button type="button" className="button secondary" disabled={selected === photos.length - 1} onClick={() => advance(1)}>Next photo</button>
      </div>}
      {enlarged ? <div className="dashboard-photo-controls" role="group" aria-label="Zoom controls">
        <button type="button" className="button secondary" disabled={zoom === 100}
          onClick={() => setZoom(value => value - 50)}>Zoom out</button>
        <span role="status">{zoom}%</span>
        <button type="button" className="button secondary" disabled={zoom === 300}
          onClick={() => setZoom(value => value + 50)}>Zoom in</button>
        <button type="button" className="button secondary" onClick={() => setZoom(100)}>Reset zoom</button>
      </div> : <>
        {seller && <p>{seller}</p>}
        {price && <strong>{price}</strong>}
        {description && <p>{description}</p>}
        {allowSave && <button type="button" className="button secondary" disabled={saveState === 'saving' || saveState === 'saved'}
          onClick={async () => {
            setSaveState('saving');
            try { await changeSavedSeller('save', id); setSaveState('saved'); }
            catch { setSaveState('failed'); }
          }}>{saveState === 'saved' ? 'Seller saved' : 'Save seller'}</button>}
        {saveState === 'failed' && <p role="alert">Could not save the seller. Try again.</p>}
        {showActions && actions?.(() => dialog.current?.close())}
      </>}
    </dialog>
  </>;
}
