'use client';

import { useEffect, useRef, useState, type ChangeEvent, type FormEvent } from 'react';
import { suggestCategory } from '../lib/category-suggestions';
import type { RequestCategory, RequestKind } from '../lib/dashboard-requests';
import { listingJpeg } from './DealTools';
import { privatePhotoPath } from './ProfilePhoto';

type Listing = {
  id: string; revision: number; title: string; description: string; kind: RequestKind; category: string;
  price: string; area: string; availability: string; answers: Record<string, string[]>; photos: string[];
};

async function storeAction(body: Record<string, unknown>, signal?: AbortSignal) {
  const response = await fetch('/api/dashboard/store', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body), signal,
  });
  const data = await response.json();
  if (!response.ok || !data.ok) throw new Error(data.message ?? (response.status === 400
    ? 'Check your listing details and category answers.' : 'Could not save or load the listing. Try again.'));
  return data;
}

export function StoreActions({ id, revision, status, onEdit, onSaved }: {
  id: string; revision: number; status: string | null; onEdit: () => void; onSaved: (message: string) => void;
}) {
  const [action, setAction] = useState('');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  const intent = useRef<string | null>(null);
  const archived = status === 'archived';
  const live = status === 'active' || status === 'published';
  const labels: Record<string, string> = { publish: 'Publish', unpublish: 'Unpublish', archive: 'Archive', restore: 'Restore' };
  const notices: Record<string, string> = { publish: 'Listing submitted for publication.', unpublish: 'Listing unpublished.',
    archive: 'Listing archived.', restore: 'Listing restored.' };
  function choose(value: string) { intent.current = null; setNotice(''); setAction(value); }
  return <div className="dashboard-row-actions">
    {!action && (archived ? <button className="button secondary" onClick={() => choose('restore')}>Restore listing</button> : <>
      <button className="button secondary" onClick={onEdit}>Edit listing</button>
      <button className="button secondary" onClick={() => choose(live ? 'unpublish' : 'publish')}>
        {live ? 'Unpublish' : 'Publish'}
      </button>
      <button className="dashboard-close" onClick={() => choose('archive')}>Archive listing</button>
    </>)}
    {action && <div className="dashboard-confirm">
      <p>{labels[action]} this listing?{action === 'publish' && ' Published listings are subject to review.'}</p>
      <button className="button primary" disabled={busy} onClick={async () => {
        if (busy) return;
        intent.current ??= crypto.randomUUID();
        setNotice('');
        setBusy(true);
        try {
          await storeAction({ action, id, revision, key: intent.current });
          choose('');
          onSaved(notices[action]);
        } catch (error) { setNotice((error as Error).message); }
        finally { setBusy(false); }
      }}>Confirm {labels[action].toLowerCase()}</button>
      <button className="button secondary" disabled={busy} onClick={() => choose('')}>Go back</button>
    </div>}
    {notice && <p role="alert">{notice}</p>}
  </div>;
}

export default function StoreEditor({ id, onClose, onSaved }: {
  id?: string; onClose: () => void; onSaved: (message: string) => void;
}) {
  const [initial, setInitial] = useState<Listing | null>(null);
  const [catalogue, setCatalogue] = useState<RequestCategory[] | null>(null);
  const [title, setTitle] = useState('');
  const [kind, setKind] = useState<RequestKind>('product');
  const [category, setCategory] = useState<string | null>(null);
  const [photos, setPhotos] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [notice, setNotice] = useState('');
  const intent = useRef<{ signature: string; key: string } | null>(null);
  useEffect(() => {
    const controller = new AbortController();
    Promise.all([
      fetch('/api/dashboard/store', { cache: 'no-store', signal: controller.signal }).then(async response => {
        if (!response.ok) throw new Error('Could not load listing categories.');
        return (await response.json()).categories as RequestCategory[];
      }),
      id ? storeAction({ action: 'read', id }, controller.signal).then(result => result.listing as Listing) : Promise.resolve(null),
    ]).then(([categories, listing]) => {
      if (controller.signal.aborted) return;
      if (listing) {
        setInitial(listing); setTitle(listing.title); setKind(listing.kind); setCategory(listing.category); setPhotos(listing.photos);
      }
      setCatalogue(categories);
    }).catch(error => { if (!controller.signal.aborted) setNotice(error.message); });
    return () => controller.abort();
  }, [id]);

  const choices = (catalogue ?? []).filter(item => item.scope === kind || item.scope === 'both');
  const selected = category === null ? suggestCategory(title, choices) : choices.find(item => item.id === category);
  async function addPhoto(event: ChangeEvent<HTMLInputElement>) {
    const file = event.currentTarget.files?.[0];
    event.currentTarget.value = '';
    if (!file || busy || uploading || photos.length >= 8) return;
    setNotice('');
    setUploading(true);
    try {
      const response = await fetch('/api/dashboard/offer-photo?purpose=store', { method: 'POST',
        headers: { 'Content-Type': 'image/jpeg', 'X-Upload-Key': crypto.randomUUID() }, body: await listingJpeg(file, true) });
      const data = await response.json();
      if (!response.ok || typeof data.mediaId !== 'string') throw new Error('Could not add the listing photo. Try again.');
      setPhotos(current => [...current, data.mediaId]);
    } catch (error) { setNotice((error as Error).message); }
    finally { setUploading(false); }
  }

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!selected || busy || uploading) return;
    const form = new FormData(event.currentTarget);
    const answers = Object.fromEntries(selected.questions.map(question => [
      question.id, form.getAll(question.id).filter(Boolean),
    ]));
    if (selected.questions.some(question => question.required && !answers[question.id].length)) {
      setNotice('Answer the required category questions.'); return;
    }
    const draft = { action: id ? 'update' : 'create', id, revision: initial?.revision, title, kind,
      description: form.get('description'), price: form.get('price'), area: form.get('area'),
      availability: form.get('availability'), category: selected.id, photos, answers };
    const signature = JSON.stringify(draft);
    if (intent.current?.signature !== signature) intent.current = { signature, key: crypto.randomUUID() };
    setNotice('');
    setBusy(true);
    try {
      await storeAction({ ...draft, key: intent.current.key });
      onSaved(id ? 'Listing saved.' : 'Draft listing created.');
    } catch (error) { setNotice((error as Error).message); }
    finally { setBusy(false); }
  }

  return <section className="dashboard-editor" aria-label={id ? 'Edit listing' : 'New listing'}>
    <div className="dashboard-editor-heading"><h3>{id ? 'Edit listing' : 'New listing'}</h3>
      <button type="button" className="button secondary" onClick={onClose} disabled={busy || uploading}>Back to store</button></div>
    {!catalogue && !notice && <p role="status">Loading the listing editor…</p>}
    {catalogue && <form onSubmit={save}>
      <fieldset disabled={busy || uploading}><legend>Listing details</legend>
        <div className="dashboard-field-grid">
          <label>Type<select value={kind} disabled={!!id} onChange={event => { setKind(event.target.value as RequestKind); setCategory(null); }}>
            <option value="product">Product</option><option value="service">Service</option></select></label>
          <label>Listing title<input value={title} onChange={event => setTitle(event.target.value)} maxLength={160} required /></label>
          <label className="dashboard-field-wide">Category<select required value={selected?.id ?? ''} onChange={event => setCategory(event.target.value)}>
            <option value="">Choose a category</option>{choices.map(item => <option key={item.id} value={item.id}>{item.label}</option>)}
          </select></label>
          <label className="dashboard-field-wide">Description<textarea name="description" defaultValue={initial?.description} rows={3} maxLength={1000} /></label>
          <label>Price label<input name="price" defaultValue={initial?.price} placeholder="$75 or From $75" maxLength={80} required /></label>
          <label>Service or pickup area<input name="area" defaultValue={initial?.area} maxLength={200} /></label>
          <label>Availability<input name="availability" defaultValue={initial?.availability} maxLength={200} /></label>
        </div>
        {selected?.questions.map(question => {
          const saved = initial?.category === selected.id ? initial.answers[question.id] ?? [] : [];
          const itemKey = `${selected.id}:${question.id}`;
          return question.multiple ? <fieldset key={itemKey} className="dashboard-question"><legend>{question.label}</legend>
            {question.options.map(item => <label key={item.id} className="dashboard-check">
              <input type="checkbox" name={question.id} value={item.id} defaultChecked={saved.includes(item.id)} />{item.label}
            </label>)}</fieldset> : <label key={itemKey} className="dashboard-question">{question.label}
            <select name={question.id} required={question.required} defaultValue={saved[0] ?? ''}>
              <option value="">Choose one</option>{question.options.map(item => <option key={item.id} value={item.id}>{item.label}</option>)}
            </select></label>;
        })}
      </fieldset>
      <fieldset disabled={busy || uploading}><legend>Listing photos</legend>
        <label>Choose a listing photo<input type="file" accept="image/jpeg,image/png,image/webp" onChange={addPhoto} disabled={photos.length >= 8} /></label>
        <div className="dashboard-offer-photos dashboard-store-photos">
          {photos.map((photo, index) => <div key={photo}>
            <img src={privatePhotoPath(photo)} alt={`Listing photo ${index + 1}`} width={104} height={104} />
            <button type="button" className="dashboard-close" onClick={() => setPhotos(current => current.filter(value => value !== photo))}>
              Remove photo {index + 1}
            </button></div>)}
        </div>
      </fieldset>
      {uploading && <p role="status">Adding photo…</p>}
      <button type="submit" className="button primary" disabled={!selected || busy || uploading}>{busy ? 'Saving…' : id ? 'Save listing' : 'Save draft'}</button>
    </form>}
    {notice && <p role="alert">{notice}</p>}
  </section>;
}
