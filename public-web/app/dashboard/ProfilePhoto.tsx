'use client';

import { useEffect, useState, type ChangeEvent } from 'react';
import type { DashboardRole } from '../lib/marketplace-dashboard';

type Avatar = { revision: number; mediaId: string | null };
type Selection = { blob: Blob; key: string };
export const privatePhotoPath = (id: string) => `/api/dashboard/photos?id=${encodeURIComponent(id)}`;

async function squareJpeg(file: File): Promise<Blob> {
  const image = await createImageBitmap(file, { imageOrientation: 'from-image' });
  try {
    const size = Math.min(image.width, image.height);
    if (!size) throw new Error('invalid image');
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = Math.min(size, 1000);
    const context = canvas.getContext('2d');
    if (!context) throw new Error('image preview unavailable');
    context.fillStyle = '#fff';
    context.fillRect(0, 0, canvas.width, canvas.height);
    context.drawImage(image, (image.width - size) / 2, (image.height - size) / 2,
      size, size, 0, 0, canvas.width, canvas.height);
    return await new Promise((resolve, reject) => canvas.toBlob(blob => {
      if (blob && blob.size <= 4 * 1024 * 1024) resolve(blob);
      else reject(new Error('image conversion failed'));
    }, 'image/jpeg', 0.88));
  } finally { image.close(); }
}

export default function ProfilePhoto({ role, onSaved }: { role: DashboardRole; onSaved?: () => void }) {
  const [avatar, setAvatar] = useState<Avatar | null>(null);
  const [selection, setSelection] = useState<Selection | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [notice, setNotice] = useState('');
  const [busy, setBusy] = useState(false);
  const [reload, setReload] = useState(0);

  useEffect(() => {
    const controller = new AbortController();
    fetch(`/api/dashboard/avatar?role=${role}`, { signal: controller.signal, cache: 'no-store' })
      .then(async response => {
        if (!response.ok) throw new Error('avatar unavailable');
        const next: Avatar = await response.json();
        if (!controller.signal.aborted) setAvatar(next);
      })
      .catch(() => {
        if (!controller.signal.aborted) setNotice('Could not load your profile photo.');
      });
    return () => controller.abort();
  }, [role, reload]);

  useEffect(() => {
    if (!selection) return;
    const url = URL.createObjectURL(selection.blob);
    setPreview(url);
    return () => URL.revokeObjectURL(url);
  }, [selection]);

  async function choose(event: ChangeEvent<HTMLInputElement>) {
    const file = event.currentTarget.files?.[0];
    event.currentTarget.value = '';
    if (!file || busy) return;
    setNotice('');
    setBusy(true);
    try {
      if (!['image/jpeg', 'image/png'].includes(file.type) || file.size > 12 * 1024 * 1024) {
        throw new Error('unsupported image');
      }
      setSelection({ blob: await squareJpeg(file), key: crypto.randomUUID() });
    } catch {
      setNotice('Choose a readable JPG or PNG under 12 MB.');
    } finally { setBusy(false); }
  }

  async function save(photo: Selection | null) {
    if (!avatar || busy) return;
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch('/api/dashboard/avatar', {
        method: photo ? 'POST' : 'DELETE',
        headers: {
          ...(photo ? { 'Content-Type': 'image/jpeg' } : {}), 'x-profile-role': role,
          'x-profile-revision': String(avatar.revision), 'x-upload-key': photo?.key ?? crypto.randomUUID(),
        },
        body: photo?.blob,
      });
      if (response.status === 409) {
        setAvatar(null);
        setSelection(null);
        setReload(value => value + 1);
        setNotice('Your profile changed elsewhere. Choose the photo again after it refreshes.');
      } else if (response.ok) {
        setAvatar(await response.json());
        setSelection(null);
        setNotice(photo ? 'Profile photo updated.' : 'Profile photo removed.');
        onSaved?.();
      } else {
        setNotice('Could not save the photo. Try again.');
      }
    } catch {
      setNotice('Could not confirm the update. Try again.');
    } finally { setBusy(false); }
  }

  const source = selection ? preview : avatar?.mediaId ? privatePhotoPath(avatar.mediaId) : null;
  return <div className="dashboard-profile">
    {source ? <img className="dashboard-avatar" src={source} width={68} height={68} alt={selection ? 'New profile photo preview' : 'Your profile photo'} />
      : <div className="dashboard-avatar dashboard-avatar-placeholder" aria-hidden="true">{role === 'buyer' ? 'B' : 'S'}</div>}
    {avatar ? <>
      <label className="dashboard-photo-picker">Change profile photo
        <input type="file" accept="image/jpeg,image/png" disabled={busy} onChange={choose} />
      </label>
      {avatar.mediaId && !selection && <button type="button" className="button secondary" disabled={busy}
        onClick={() => { if (window.confirm('Remove your profile photo?')) void save(null); }}>Remove photo</button>}
      {selection && <div className="dashboard-photo-actions">
        <button type="button" className="button primary" disabled={busy} onClick={() => void save(selection)}>{busy ? 'Saving…' : 'Save photo'}</button>
        <button type="button" className="button secondary" disabled={busy} onClick={() => setSelection(null)}>Discard</button>
      </div>}
    </> : notice && <button type="button" className="dashboard-sign-out" onClick={() => {
      setNotice(''); setReload(value => value + 1);
    }}>Retry profile photo</button>}
    {notice && <p role="status">{notice}</p>}
  </div>;
}
