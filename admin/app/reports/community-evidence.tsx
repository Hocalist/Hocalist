"use client";

import { useEffect, useRef, useState } from "react";
import { adminRpc } from "../lib/admin-client";

type CapturedText = {
  author_name: string;
  body: string;
  headline?: string | null;
};

type Evidence = {
  captured_at: string;
  post: CapturedText;
  reply: CapturedText | null;
  photos: string[];
  content_available: boolean;
  removed_at: string | null;
};

type RemovalResult =
  | { status: 'removed'; removed_at: string; revision: number; response: string | null }
  | { status: 'already_unavailable' };

export function CommunityEvidence({ caseId, onRemoved, disabled }: {
  caseId: string;
  onRemoved: (revision: number, response: string | null) => void;
  disabled: boolean;
}) {
  const [evidence, setEvidence] = useState<Evidence | null | undefined>();
  const [error, setError] = useState(false);
  const [expanded, setExpanded] = useState<number | null>(null);
  const [confirming, setConfirming] = useState(false);
  const [removalError, setRemovalError] = useState(false);
  const [removing, setRemoving] = useState(false);
  const inFlight = useRef(false);
  const mounted = useRef(false);

  useEffect(() => {
    let active = true;
    mounted.current = true;
    void adminRpc("admin_community_report_evidence", { p_case_id: caseId }).then((result) => {
      if (!active) return;
      if (!result.ok) {
        setError(true);
        return;
      }
      const data = result.data as Evidence | null;
      if (data !== null && (!data?.post || !Array.isArray(data.photos))) {
        setError(true);
        return;
      }
      setEvidence(data);
    });
    return () => { active = false; mounted.current = false; };
  }, [caseId]);

  async function removeContent() {
    if (disabled || inFlight.current) return;
    inFlight.current = true;
    setRemoving(true);
    setRemovalError(false);
    try {
      const result = await adminRpc('admin_remove_reported_community_content', { p_case_id: caseId });
      if (!mounted.current) return;
      if (!result.ok) {
        setRemovalError(true);
        return;
      }
      const removal = result.data as RemovalResult | null;
      if (removal?.status !== 'removed' && removal?.status !== 'already_unavailable') {
        setRemovalError(true);
        return;
      }
      setConfirming(false);
      setEvidence(current => current && {
        ...current,
        content_available: false,
        removed_at: removal.status === 'removed' ? removal.removed_at : null,
      });
      if (removal.status === 'removed') onRemoved(removal.revision, removal.response);
    } catch {
      setRemovalError(true);
    } finally {
      inFlight.current = false;
      setRemoving(false);
    }
  }

  if (error) return <p role="alert">Community evidence could not be loaded.</p>;
  if (evidence === undefined) return <p role="status">Loading Community evidence…</p>;
  if (evidence === null) return null;
  const content = evidence.reply ? 'reply' : 'post';

  return (
    <section aria-label="Reported Community evidence">
      <h3>Reported Community evidence</h3>
      <p>Captured {new Date(evidence.captured_at).toLocaleString()}</p>
      {evidence.reply && (
        <article className="decision-note">
          <strong>Reported reply · {evidence.reply.author_name}</strong>
          <p style={{ whiteSpace: "pre-wrap", overflowWrap: "anywhere" }}>{evidence.reply.body}</p>
        </article>
      )}
      {evidence.removed_at ? (
        <p role="status">Removed from Community</p>
      ) : !evidence.content_available ? (
        <p role="status">This {content} is already unavailable in Community.</p>
      ) : confirming ? (
        <div className="decision-note">
          <p>Remove this {content} from Community? The report evidence stays here and the reporter receives a case update.</p>
          <div className="form-actions">
            <button type="button" onClick={() => setConfirming(false)} disabled={removing}>Keep {content}</button>
            <button type="button" className="primary" onClick={() => void removeContent()} disabled={disabled || removing}>
              {removing ? 'Removing…' : 'Confirm removal'}
            </button>
          </div>
        </div>
      ) : (
        <button type="button" onClick={() => setConfirming(true)} disabled={disabled}>Remove {content}</button>
      )}
      {removalError && <p role="alert">Removal could not be confirmed. Try again or reopen the case to check its status.</p>}
      <article className="decision-note">
        <strong>{evidence.reply ? "Original post" : "Reported post"} · {evidence.post.author_name}</strong>
        {evidence.post.headline && <h4>{evidence.post.headline}</h4>}
        <p style={{ whiteSpace: "pre-wrap", overflowWrap: "anywhere" }}>{evidence.post.body}</p>
      </article>
      {evidence.photos.length > 0 && (
        <>
          <h4>Photos from the original post</h4>
          <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
            {evidence.photos.map((photo, index) => (
              <button
                key={index}
                type="button"
                aria-label={`View evidence photo ${index + 1}`}
                aria-expanded={expanded === index}
                onClick={() => setExpanded(expanded === index ? null : index)}
              >
                <img
                  src={`data:image/jpeg;base64,${photo}`}
                  alt=""
                  style={{ display: "block", width: 64, height: 64, objectFit: "cover" }}
                />
              </button>
            ))}
          </div>
          {expanded !== null && (
            <img
              src={`data:image/jpeg;base64,${evidence.photos[expanded]}`}
              alt={`Captured Community evidence photo ${expanded + 1}`}
              style={{ display: "block", maxWidth: "100%", maxHeight: 430, marginTop: 10 }}
            />
          )}
        </>
      )}
    </section>
  );
}
