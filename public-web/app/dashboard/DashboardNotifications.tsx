'use client';

import { useEffect, useRef, useState } from 'react';
import type { NotificationDestination, NotificationItem, NotificationPage } from '../lib/dashboard-notifications';
import DashboardIcon from './DashboardIcon';

function activityTime(value: string) {
  const elapsed = Math.max(0, Math.floor((Date.now() - Date.parse(value)) / 60000));
  if (!elapsed) return 'Just now';
  const format = new Intl.RelativeTimeFormat(undefined, { style: 'short', numeric: 'auto' });
  return elapsed < 60 ? format.format(-elapsed, 'minute') : elapsed < 1440 ?
    format.format(-Math.floor(elapsed / 60), 'hour') : format.format(-Math.floor(elapsed / 1440), 'day');
}

async function inbox(cursor?: string, signal?: AbortSignal): Promise<NotificationPage> {
  const query = cursor ? `?cursor=${encodeURIComponent(cursor)}` : '';
  const response = await fetch(`/api/dashboard/notifications${query}`, { cache: 'no-store', signal });
  if (!response.ok) throw new Error('inbox_unavailable');
  return response.json();
}

export function useDashboardNotifications(enabled: boolean) {
  const [page, setPage] = useState<NotificationPage | null>(null);
  const [unavailable, setUnavailable] = useState(false);
  const [generation, setGeneration] = useState(0);
  const [older, setOlder] = useState<NotificationPage | null>(null);
  const [busy, setBusy] = useState(false);
  const actionInFlight = useRef(false);
  const [error, setError] = useState('');

  function refresh() { setGeneration(value => value + 1); }
  function clear() { setPage(null); setOlder(null); setError(''); setUnavailable(false); }
  useEffect(() => {
    if (!enabled) return;
    const controller = new AbortController();
    let loading = false;
    async function load() {
      if (loading) return;
      loading = true;
      try {
        const result = await inbox(undefined, controller.signal);
        if (!controller.signal.aborted && !actionInFlight.current) { setPage(result); setUnavailable(false); }
      } catch { if (!controller.signal.aborted) setUnavailable(true); }
      finally { loading = false; }
    }
    void load();
    const timer = window.setInterval(() => { if (!document.hidden) void load(); }, 15000);
    function visible() { if (!document.hidden) void load(); }
    document.addEventListener('visibilitychange', visible);
    return () => { controller.abort(); window.clearInterval(timer); document.removeEventListener('visibilitychange', visible); };
  }, [enabled, generation]);

  async function more() {
    const cursor = older ? older.next : page?.next;
    if (!cursor || actionInFlight.current) return;
    actionInFlight.current = true;
    setBusy(true);
    setError('');
    try {
      const result = await inbox(cursor);
      setOlder(current => ({ ...result, items: [...(current?.items ?? []), ...result.items] }));
    } catch { setError('Could not load older notifications.'); }
    finally { actionInFlight.current = false; setBusy(false); }
  }
  async function update(type: 'all' | 'read' | 'open', item?: NotificationItem) {
    if (actionInFlight.current) return null;
    actionInFlight.current = true;
    setBusy(true);
    setError('');
    try {
      const response = await fetch('/api/dashboard/notifications', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ type, id: item?.id, ...(type === 'open' ? { target: item?.target } : {}) }),
      });
      if (!response.ok) throw new Error('notification_action_unavailable');
      const data = await response.json() as { destination: NotificationDestination | null };
      const mark = (value: NotificationPage | null) => value && ({
        ...value, unread: type === 'all' ? 0 : Math.max(0, value.unread - (item && !item.read ? 1 : 0)),
        items: value.items.map(row => type === 'all' || row.id === item?.id ? { ...row, read: true } : row),
      });
      setPage(mark);
      setOlder(mark);
      refresh();
      return data.destination;
    } catch {
      setError(type === 'open' ? 'This item could not be opened. It may no longer be available.' : 'Could not update notifications. Try again.');
      return null;
    } finally { actionInFlight.current = false; setBusy(false); }
  }
  const combined = page ? [...page.items, ...(older?.items ?? []).filter(item => !page.items.some(row => row.id === item.id))] : [];
  return { page, combined, hasMore: Boolean(older ? older.next : page?.next), unavailable, busy, error, more, update, refresh, clear };
}

export function NotificationList({ notices, recent, onOpen, onAll }: {
  notices: ReturnType<typeof useDashboardNotifications>;
  recent?: boolean;
  onAll?: () => void;
  onOpen: (destination: NotificationDestination) => void;
}) {
  const { page, combined, hasMore, unavailable, busy, error, more, update, refresh } = notices;
  const items = recent ? combined.slice(0, 3) : combined;
  async function open(item: NotificationItem) {
    const destination = await update('open', item);
    if (destination) onOpen(destination);
  }
  return <section className={recent ? 'dashboard-recent' : 'dashboard-inbox'} aria-label={recent ? 'Recent activity' : 'Notification inbox'}>
    {recent ? <header><h3>Recent activity</h3>{onAll && <button className="buyer-link" onClick={onAll}>View all</button>}</header> : <div className="dashboard-row-actions">
      <button type="button" className="button secondary" onClick={refresh} disabled={busy}>Refresh</button>
      {!!page?.unread && <button type="button" className="button secondary" onClick={() => void update('all')} disabled={busy}>Mark all as read</button>}
    </div>}
    {!page && !unavailable && <p role="status">Loading activity…</p>}
    {unavailable && <p role="status">Notifications are temporarily unavailable.</p>}
    {page && !items.length && <p>No activity yet.</p>}
    {error && <p role="alert">{error}</p>}
    {recent && !!items.length && <ul className="dashboard-activity-list">
      {items.map(item => {
        const content = <>
          <span className="dashboard-activity-icon"><DashboardIcon name={item.target?.kind === 'meeting' ? 'meeting' :
            item.target?.kind === 'offer' ? 'offers' : 'chats'} /></span>
          <span className="dashboard-activity-copy"><strong>{item.title}</strong>
            {item.created && <time dateTime={item.created}>{activityTime(item.created)}</time>}
          </span>
          {item.target && <DashboardIcon name="arrow" />}
        </>;
        return <li key={item.id}>{item.target ? <button type="button" disabled={busy} onClick={() => void open(item)}>{content}</button> :
          <div>{content}</div>}</li>;
      })}
    </ul>}
    {!recent && !!items.length && <ul className="dashboard-notice-list">
      {items.map(item => <li key={item.id} data-unread={!item.read}>
        <div><strong>{item.title}</strong>{!item.read && <span className="dashboard-status">Unread</span>}</div>
        {!recent && item.body && <p>{item.body}</p>}
        {item.created && <time dateTime={item.created}>{new Date(item.created).toLocaleString()}</time>}
        <div className="dashboard-row-actions">
          {item.target && <button type="button" className="button secondary" disabled={busy} onClick={() => void open(item)}>
            Open {item.target.kind === 'meeting' ? 'meetup' : item.target.kind}</button>}
          {!recent && !item.read && <button type="button" className="dashboard-close" disabled={busy} onClick={() => void update('read', item)}>
            Mark as read
          </button>}
        </div>
      </li>)}
    </ul>}
    {!recent && hasMore && <button type="button" className="button secondary" disabled={busy} onClick={() => void more()}>Load older notifications</button>}
  </section>;
}
