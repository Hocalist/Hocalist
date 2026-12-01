"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { Status } from "../components";
import { adminRpc } from "../lib/admin-client";

const labels = {
  blocked: "On hold", ready: "Ready for review", approved: "Approved for erasure", cancelled: "Canceled",
  manual_review: "Manual erasure review", erased: "Profile erased",
} as const;
const holdLabels: Record<string, string> = {
  renewals_pending: "Renewals not yet verified",
  withdrawal_processing: "Payout processing",
  earned_rewards: "Unsettled earned rewards",
  remaining_credits: "Remaining HocaCredits",
  active_meetups: "Active meetup",
  credit_reservation: "Reserved targeting credits",
  active_restriction: "Account restriction",
  recorded_restriction: "Open restriction record",
};
type Row = {
  id: string; user_id: string; revision: number; requested_at: string;
  renewals_stopped_at: string | null; approved_at: string | null; erased_at: string | null;
  state: keyof typeof labels; holds: {kind: string}[];
};
type Page = {rows: Row[]; next_cursor: string | null};

function isPage(value: unknown): value is Page {
  if (!value || typeof value !== "object") return false;
  const page = value as Page;
  return (page.next_cursor === null || typeof page.next_cursor === "string") &&
    Array.isArray(page.rows) && page.rows.every(row => row && typeof row.id === "string" &&
      typeof row.user_id === "string" && Number.isSafeInteger(row.revision) &&
      typeof row.requested_at === "string" && Object.hasOwn(labels, row.state) &&
      Array.isArray(row.holds) && row.holds.every(hold => typeof hold?.kind === "string"));
}

function date(value: string) {
  return new Date(value).toLocaleString();
}

export function DeletionQueue() {
  const [page, setPage] = useState<Page | null>(null);
  const [cancelled, setCancelled] = useState(false);
  const [loading, setLoading] = useState(true);
  const [approval, setApproval] = useState<Row | null>(null);
  const [checked, setChecked] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState("");
  const generation = useRef(0);
  const submitInFlight = useRef(false);

  const load = useCallback(async (cursor: string | null = null) => {
    const version = ++generation.current;
    setLoading(true);
    setError("");
    const result = await adminRpc("admin_deletion_queue", {p_after: cursor, p_include_cancelled: cancelled});
    if (version !== generation.current) return;
    setLoading(false);
    if (!result.ok || !isPage(result.data)) {
      setPage(null);
      setError("The deletion queue could not be loaded. Check your administrator session and try again.");
      return;
    }
    const next = result.data;
    setPage(previous => cursor && previous ? {...next, rows: [...previous.rows, ...next.rows]} : next);
  }, [cancelled]);

  useEffect(() => {
    void load();
    return () => { generation.current++; };
  }, [load]);

  async function approve() {
    if (!approval || !checked || submitInFlight.current) return;
    submitInFlight.current = true;
    setSaving(true);
    setNotice("");
    try {
      const erase = approval.state === "approved";
      const result = await adminRpc(erase ? "admin_deletion_erase_profile" : "admin_deletion_approve", {
        p_request: approval.id, p_expected_revision: approval.revision,
      });
      const response = result.ok ? (result.data as {result?: string} | null)?.result : null;
      if (response === "erased") setNotice("Marketplace profile erased. Necessary billing records were retained.");
      else if (response === "approved") setNotice("Approval recorded. Erasure is still pending.");
      else if (response === "manual_review") setNotice("This account has records that need a manual erasure review.");
      else if (response === "blocked") setNotice("The request has a new hold. Review it before continuing.");
      else if (response === "cancelled" || response === "stale") setNotice("This request changed. Review its current status.");
      else setNotice("The action could not be confirmed. Refresh the queue to check the request.");
      setApproval(null);
      setChecked(false);
      await load();
    } finally {
      setSaving(false);
      submitInFlight.current = false;
    }
  }

  return <section className="table-card" aria-label="Account deletion queue">
    <div className="section-heading">
      <h2>Deletion queue</h2>
      <button type="button" disabled={loading || saving || !!approval} onClick={() => void load()}>Refresh queue</button>
    </div>
    <label><input type="checkbox" checked={cancelled} disabled={saving || !!approval}
      onChange={event => { setPage(null); setCancelled(event.target.checked); }} /> Include canceled requests</label>
    {loading && <p role="status">Checking requests and holds…</p>}
    {error && <p role="alert">{error}</p>}
    {notice && <p role="status">{notice}</p>}
    {page?.rows.length === 0 && <p>No deletion requests in this view.</p>}
    {page && page.rows.length > 0 && <div className="table-scroll"><table>
      <thead><tr><th scope="col">Account</th><th scope="col">Requested</th><th scope="col">Renewals</th>
        <th scope="col">Status</th><th scope="col">Current holds</th><th scope="col">Review</th></tr></thead>
      <tbody>{page.rows.map(row => <tr key={row.id}>
        <td>{row.user_id}</td><td>{date(row.requested_at)}</td>
        <td>{row.renewals_stopped_at ? "Stopped" : "Unverified"}</td>
        <td><Status>{labels[row.state]}</Status></td>
        <td>{row.holds.length > 0 ? <ul>{row.holds.map((hold, index) =>
          <li key={hold.kind + index}>{holdLabels[hold.kind] ?? "Manual review required"}</li>
        )}</ul> : "None"}</td>
        <td>{row.state === "ready" && <button type="button" disabled={loading || saving || !!approval}
          onClick={() => { setApproval(row); setChecked(false); }}>Review approval</button>}
          {row.state === "approved" && <button type="button" disabled={loading || saving || !!approval}
            onClick={() => { setApproval(row); setChecked(false); }}>Review profile erasure</button>}
          {row.state === "erased" && row.erased_at && date(row.erased_at)}
          {row.state === "manual_review" && "Additional marketplace records need review"}</td>
      </tr>)}</tbody>
    </table></div>}
    {approval && <section className="ledger-detail" aria-labelledby="approve-deletion">
      <h3 id="approve-deletion">{approval.state === "approved" ? "Erase marketplace profile" : "Approve for erasure"}</h3>
      <p>Account {approval.user_id}. {approval.state === "approved"
        ? "This permanently removes the marketplace profile and private profile details and closes marketplace access. Required payout and billing records are kept."
        : "Approval records a handoff for erasure."}</p>
      <label><input type="checkbox" disabled={saving} checked={checked} onChange={event => setChecked(event.target.checked)} />
        {approval.state === "approved"
          ? "I confirm permanent removal of this marketplace profile."
          : "I reviewed this account and its current holds."}
      </label>
      <p><button type="button" className="primary" disabled={!checked || saving} onClick={() => void approve()}>
        {saving ? "Saving…" : approval.state === "approved" ? "Permanently erase profile" : "Approve for erasure"}
      </button>{" "}<button type="button" disabled={saving} onClick={() => setApproval(null)}>Back</button></p>
    </section>}
    {!!page?.next_cursor && <button type="button" disabled={loading || saving || !!approval}
      onClick={() => void load(page.next_cursor)}>Load more requests</button>}
  </section>;
}
