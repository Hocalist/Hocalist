'use client';

import { useEffect, useRef, useState, type FormEvent } from 'react';
import type { RequestCategory, RequestKind } from '../lib/dashboard-requests';
import { suggestCategory } from '../lib/category-suggestions';

type EditRequest = {
  id: string; revision: number; kind: RequestKind; title: string; description: string; category: string;
  answers: Record<string, string[]>; condition: string | null; serviceType: string | null; quantity: number;
  minimum: string; maximum: string; acceptsHigher: boolean; area: string;
};

export default function RequestEditor({ id, onClose, onPosted }: { id?: string; onClose: () => void; onPosted: () => void }) {
  const [kind, setKind] = useState<RequestKind>('product');
  const [title, setTitle] = useState('');
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [catalogue, setCatalogue] = useState<RequestCategory[] | null>(null);
  const [catalogueError, setCatalogueError] = useState(false);
  const [catalogueRetry, setCatalogueRetry] = useState(0);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');
  const [initial, setInitial] = useState<EditRequest | null>(null);
  const intent = useRef<{ fields: string; key: string } | null>(null);

  useEffect(() => {
    const controller = new AbortController();
    async function load(path: string) {
      const response = await fetch(path, { signal: controller.signal, cache: 'no-store' });
      if (!response.ok) throw new Error('request editor unavailable');
      return response.json();
    }
    Promise.all([load('/api/dashboard/requests'),
      id ? load(`/api/dashboard/requests?id=${id}`) : Promise.resolve(null)])
      .then(([data, saved]) => {
        if (controller.signal.aborted) return;
        if (saved) {
          const draft = saved.draft as EditRequest;
          setInitial(draft); setKind(draft.kind); setTitle(draft.title); setCategoryId(draft.category);
        }
        setCatalogue(data.categories);
      })
      .catch(() => { if (!controller.signal.aborted) setCatalogueError(true); });
    return () => controller.abort();
  }, [catalogueRetry, id]);

  const choices = (catalogue ?? []).filter(category => category.scope === kind || category.scope === 'both');
  const suggestion = suggestCategory(title, choices);
  const selected = choices.find(category => category.id === categoryId);
  const category = categoryId === null ? suggestion : selected;

  async function post(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (busy || !category) return;
    const form = new FormData(event.currentTarget);
    const answers = Object.fromEntries(category.questions.map(question => [
      question.id, form.getAll(`answer-${question.id}`).filter(Boolean),
    ]));
    if (category.questions.some(question => question.required && !answers[question.id].length)) {
      setNotice('Answer the required category questions before posting.');
      return;
    }
    const minimum = String(form.get('minimum') ?? '');
    const maximum = String(form.get('maximum') ?? '');
    if (minimum && maximum && Number(minimum) > Number(maximum)) {
      setNotice('The maximum budget must be at least the minimum.');
      return;
    }
    const draft = {
      ...(initial ? { id: initial.id, revision: initial.revision } : {}),
      kind, title, description: form.get('description'), category: category.id, answers,
      condition: form.get('condition'), serviceType: form.get('serviceType'),
      quantity: kind === 'product' ? form.get('quantity') : '1',
      minimum, maximum, acceptsHigher: form.has('acceptsHigher'),
      city: form.get('city'), region: form.get('region'), postcode: form.get('postcode'),
      timezone: Intl.DateTimeFormat().resolvedOptions().timeZone,
    };
    const fields = JSON.stringify(draft);
    if (intent.current?.fields !== fields) intent.current = { fields, key: crypto.randomUUID() };
    setBusy(true);
    setNotice('');
    try {
      const response = await fetch('/api/dashboard/requests', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...draft, key: intent.current.key }),
      });
      if (response.ok) onPosted();
      else setNotice(response.status === 409 ? 'This request changed or cannot be edited. Reopen it to see the latest version.' :
        response.status === 400
        ? 'Check your request details and required category answers.'
        : 'Could not confirm the request. Check My requests or retry with the same details.');
    } catch {
      setNotice('Could not confirm the request. Check My requests or retry with the same details.');
    } finally {
      setBusy(false);
    }
  }

  return <section className="dashboard-editor" aria-labelledby="request-editor-title">
    <div className="dashboard-editor-heading">
      <div><h3 id="request-editor-title">{id ? 'Edit request' : 'Post a new request'}</h3><p>Tell nearby sellers what you need.</p></div>
      <button type="button" className="button secondary" onClick={onClose} disabled={busy}>Back to requests</button>
    </div>
    {catalogueError && <button className="button secondary" type="button" onClick={() => {
      setCatalogueError(false); setCatalogueRetry(value => value + 1);
    }}>Retry request editor</button>}
    {!catalogue && !catalogueError && <p role="status">Loading request editor…</p>}
    {catalogue && <form onSubmit={post}>
      <fieldset disabled={busy}>
        <legend>What are you looking for?</legend>
        <div className="dashboard-field-grid">
          <label>Request type<select value={kind} onChange={event => {
            setKind(event.target.value === 'service' ? 'service' : 'product');
            setCategoryId(null);
          }}><option value="product">Product</option><option value="service">Service</option></select></label>
          <label>Title<input required name="title" maxLength={160} value={title} onChange={event => setTitle(event.target.value)} /></label>
          <label className="dashboard-field-wide">Description<textarea rows={3} name="description" maxLength={500} defaultValue={initial?.description} /></label>
          <label className="dashboard-field-wide">Category
            <select required value={category?.id ?? ''} onChange={event => setCategoryId(event.target.value)}>
              <option value="">Choose a category</option>
              {choices.map(option => {
                const parent = choices.find(candidate => candidate.id === option.parentId);
                return <option key={option.id} value={option.id}>{parent ? `${parent.label} › ` : ''}{option.label}</option>;
              })}
            </select>
          </label>
          {suggestion && categoryId === null && <p role="status" className="dashboard-field-wide dashboard-form-note">
            Suggested category: {suggestion.label}. You can choose another.
          </p>}
          {categoryId !== null && suggestion && categoryId !== suggestion.id &&
            <button className="button secondary dashboard-field-wide" type="button" onClick={() => setCategoryId(null)}>
              Use suggested category: {suggestion.label}
            </button>}
          {kind === 'product' ? <>
            <label>Condition<select name="condition" required defaultValue={initial?.condition ?? 'used'}><option value="used">Used</option><option value="new_item">New</option></select></label>
            <label>Quantity<input name="quantity" type="number" min={1} max={99} defaultValue={initial?.quantity ?? 1} required /></label>
          </> : <label>Frequency<select name="serviceType" required defaultValue={initial?.serviceType ?? 'one_time'}><option value="one_time">One-time</option><option value="ongoing">Ongoing</option></select></label>}
        </div>
        {category?.questions.map(question => question.multiple
          ? <fieldset key={`${category.id}:${question.id}`} className="dashboard-question"><legend>{question.label}{question.required && ' (required)'}</legend>
            {question.options.map(option => <label key={option.id} className="dashboard-check">
              <input name={`answer-${question.id}`} type="checkbox" value={option.id}
                defaultChecked={initial?.category === category.id && initial.answers[question.id]?.includes(option.id)} />{option.label}
            </label>)}</fieldset>
          : <label key={`${category.id}:${question.id}`} className="dashboard-question">{question.label}
            <select name={`answer-${question.id}`} required={question.required}
              defaultValue={initial?.category === category.id ? initial.answers[question.id]?.[0] ?? '' : ''}>
              <option value="">Choose one</option>{question.options.map(option => <option key={option.id} value={option.id}>{option.label}</option>)}
            </select>
          </label>)}
      </fieldset>
      <fieldset disabled={busy}>
        <legend>Budget and area</legend>
        <div className="dashboard-field-grid">
          <label>Minimum (USD)<input name="minimum" inputMode="decimal" type="number" step=".01" min="0" max="99999999.99" defaultValue={initial?.minimum} /></label>
          <label>Maximum (USD)<input name="maximum" inputMode="decimal" type="number" step=".01" min="0" max="99999999.99" defaultValue={initial?.maximum} /></label>
          <label className="dashboard-check dashboard-field-wide"><input name="acceptsHigher" type="checkbox" defaultChecked={initial?.acceptsHigher} />Consider offers above my budget</label>
          {initial ? <p className="dashboard-field-wide">{initial.area ? `Request area: ${initial.area}` : 'Your saved request location will be kept.'}</p> : <>
          <label>City<input name="city" required maxLength={150} /></label>
          <label>State<input name="region" required maxLength={150} /></label>
          <label>ZIP code (optional)<input name="postcode" inputMode="numeric" maxLength={40} /></label></>}
        </div>
      </fieldset>
      {notice && <p role="alert">{notice}</p>}
      <button type="submit" className="button primary" disabled={busy || !category}>{busy ? 'Saving…' : id ? 'Save request' : 'Post request'}</button>
    </form>}
  </section>;
}
