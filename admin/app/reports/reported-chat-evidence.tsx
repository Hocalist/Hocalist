"use client";
import { useEffect, useState } from 'react';
import { adminRpc } from '../lib/admin-client';

type Message = { speaker: 'Reporter' | 'Reported account'; text: string; sent_at: string; has_attachment: boolean };

export function ReportedChatEvidence({caseId}: {caseId: string}) {
  const [messages, setMessages] = useState<Message[] | null>(null);
  const [error, setError] = useState(false);
  useEffect(() => {
    let active = true;
    void adminRpc('admin_chat_report_evidence', {p_case_id: caseId}).then(result => {
      if (!active) return;
      const items = result.ok ? (result.data as {items?: Message[]}).items : null;
      if (!Array.isArray(items)) { setError(true); return; }
      setMessages(items);
    });
    return () => { active = false; };
  }, [caseId]);

  if (error) return <p role="alert">Reported chat evidence could not be loaded.</p>;
  if (messages === null) return <p role="status">Loading reported chat evidence…</p>;
  if (messages.length === 0) return null;
  return <section aria-label="Reported chat evidence">
    <h3>Reported chat evidence</h3>
    <p>Up to 12 recent messages captured when the report was filed.</p>
    {messages.map((message, index) => <article className="decision-note" key={index}>
      <strong>{message.speaker}</strong>
      <p style={{whiteSpace: 'pre-wrap', overflowWrap: 'anywhere'}}>{message.text}</p>
      {message.has_attachment && <p>Image attachment referenced in the chat.</p>}
      <small>{new Date(message.sent_at).toLocaleString()}</small>
    </article>)}
  </section>;
}
