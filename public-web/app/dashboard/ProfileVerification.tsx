'use client';

import { useRef, useState, type FormEvent } from 'react';
import { listingJpeg } from './DealTools';
import { privatePhotoPath } from './ProfilePhoto';

type Role = 'seller' | 'buyer';
type Vehicle = { color: string; make: string; model: string; model_year: number | null };
type Item = { id: string; kind: 'identity' | 'business'; status: string; note: string;
  decision_reason?: string; evidence_media_ids: string[] };
type Review = { items: Item[] };

async function request<T>(role: Role, data: object): Promise<{user: string; data: T}> {
  const response = await fetch('/api/dashboard/verification', {
    method: 'POST', headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({role, ...data}), cache: 'no-store',
  });
  if (!response.ok) {
    if (response.status === 403) throw Error('Check that you’re signed in to the right account.');
    if (response.status === 409) throw Error('Could not save the change. Refresh to check the latest status.');
    throw Error('Could not complete this request. Please try again.');
  }
  return response.json();
}

export function VehicleDetails({role}: {role: Role}) {
  const [vehicle, setVehicle] = useState<{user: string; data: Vehicle | null}>();
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);

  async function load() {
    setBusy(true);
    setMessage('');
    try {
      setVehicle(await request<Vehicle | null>(role, {action: 'status', section: 'vehicle'}));
    } catch {
      setMessage('Could not load vehicle details. Reopen this section to try again.');
    } finally { setBusy(false); }
  }

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!vehicle || busy) return;
    const form = new FormData(event.currentTarget);
    setBusy(true);
    setMessage('');
    try {
      await request(role, {action: 'vehicle', user: vehicle.user, color: form.get('color'),
        make: form.get('make'), model: form.get('model'), year: Number(form.get('year'))});
      setMessage('Vehicle details saved.');
    } catch {
      setMessage('Could not save your vehicle. Check the details and try again.');
    } finally { setBusy(false); }
  }

  const current = vehicle?.data;
  return <details className="dashboard-confirm" onToggle={event => {
    if (event.currentTarget.open && !vehicle && !busy) void load();
  }}>
    <summary>Vehicle details</summary>
    {vehicle && <form className="dashboard-editor" onSubmit={save}>
      <fieldset disabled={busy}>
        <legend>Vehicle for meetups</legend>
        <label>Color<input name="color" required maxLength={40} defaultValue={current?.color}/></label>
        <label>Make<input name="make" required maxLength={60} defaultValue={current?.make}/></label>
        <label>Model<input name="model" required maxLength={60} defaultValue={current?.model}/></label>
        <label>Model year<input name="year" type="number" required min={1886}
          max={new Date().getFullYear()+2} defaultValue={current?.model_year ?? ''}/></label>
      </fieldset>
      <button className="button primary" disabled={busy}>Save vehicle details</button>
    </form>}
    {message && <p role="status">{message}</p>}
  </details>;
}

export function SellerVerification() {
  const [review, setReview] = useState<{user: string; data: Review}>();
  const [photos, setPhotos] = useState<string[]>([]);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');
  const retry = useRef<{payload: string; key: string} | null>(null);
  const pending = review?.data.items.find(item => item.status === 'pending');
  const remaining = 8 - (pending?.evidence_media_ids.length ?? 0) - photos.length;

  async function refresh() {
    const result = await request<Review>('seller', {action: 'status'});
    if (review && result.user !== review.user) setPhotos([]);
    setReview(result);
  }

  async function run(task: () => Promise<void>) {
    if (busy) return;
    setBusy(true);
    setMessage('');
    try { await task(); }
    catch (error) { setMessage(error instanceof Error ? error.message : 'Please try again.'); }
    finally { setBusy(false); }
  }

  async function upload(files: File[]) {
    if (!review || !files.length) return;
    if (files.length > remaining) throw Error('You can include up to eight photos per review.');
    for (const file of files) {
      const body = await listingJpeg(file);
      const result = await fetch('/api/dashboard/offer-photo?purpose=review', {
        method: 'POST', headers: {'Content-Type': 'image/jpeg', 'X-Upload-Key': crypto.randomUUID(),
          'X-Account-Id': review.user}, body,
      });
      if (!result.ok) throw Error('Could not add this photo. Check the file and try again.');
      const {mediaId} = await result.json();
      setPhotos(previous => [...previous, mediaId]);
    }
  }

  async function change(data: object) {
    if (!review) return;
    const payload = JSON.stringify(data);
    if (retry.current?.payload !== payload) retry.current = {payload, key: crypto.randomUUID()};
    try {
      await request('seller', {...data, user: review.user, key: retry.current.key});
    } catch (error) {
      if ('action' in data && data.action === 'submit') {
        await refresh();
        throw Error('Check the review status. If your review is pending, save the photos to it.');
      }
      throw error;
    }
    if (!('media' in data)) setPhotos([]);
    await refresh();
    retry.current = null;
    setMessage('Your review has been updated.');
  }

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const note = String(form.get('note') ?? '').trim();
    if (!pending && note.length < 10) {
      setMessage('Add at least 10 characters to your review note.');
      return;
    }
    void run(() => change(pending ? {action: 'attach', submission: pending.id, photos} :
      {action: 'submit', kind: form.get('kind'), note, photos}));
  }

  return <details className="dashboard-confirm" onToggle={event => {
    if (event.currentTarget.open && !review) void run(refresh);
  }}>
    <summary>Seller verification</summary>
    {review && <>
      <p>Only you and our review team can see these photos. Our team checks your submission before approving it.</p>
      {review.data.items.map(item => <article key={item.id}>
        <h3>{item.kind === 'identity' ? 'Identity' : 'Business'} review · {item.status.replaceAll('_', ' ')}</h3>
        <p>{item.note}</p>
        {item.decision_reason && <p>{item.decision_reason}</p>}
        <div className="dashboard-photo-strip">
          {item.evidence_media_ids.map((id, index) => <div key={id}>
            <img width="90" src={privatePhotoPath(id)} alt={'Review evidence ' + (index+1)}/>
            {item.status === 'pending' && <button type="button" disabled={busy}
              onClick={() => void run(() => change({action: 'detach', submission: item.id, media: id}))}>
              Remove photo {index+1}
            </button>}
          </div>)}
        </div>
      </article>)}
      <form className="dashboard-editor" onSubmit={submit} key={pending?.id ?? 'new'}>
        <fieldset disabled={busy}>
          {!pending && <>
            <label>Review type<select name="kind"><option value="identity">Identity</option>
              <option value="business">Business</option></select></label>
            <label>Review note<textarea name="note" required minLength={10} maxLength={2000} rows={3}
              placeholder="Tell us about the photos you’re sending."/></label>
          </>}
          {remaining > 0 && <label>Add private photos<input type="file" multiple accept="image/jpeg,image/png,image/webp"
            onChange={event => {
              const files = Array.from(event.target.files ?? []);
              event.target.value = '';
              void run(() => upload(files));
            }}/></label>}
          <div className="dashboard-photo-strip">
            {photos.map((id,index) => <button key={id} type="button" onClick={() => setPhotos(photos.filter(photo => photo !== id))}>
              <img width="90" src={privatePhotoPath(id)} alt={'New evidence ' + (index+1)}/>Remove
            </button>)}
          </div>
        </fieldset>
        <button className="button primary" disabled={busy || (!!pending && !photos.length)}>
          {pending ? 'Save photos to this review' : 'Submit for review'}
        </button>
      </form>
    </>}
    <button type="button" className="button secondary" disabled={busy} onClick={() => void run(refresh)}>Refresh review status</button>
    {message && <p role="status">{message}</p>}
  </details>;
}
