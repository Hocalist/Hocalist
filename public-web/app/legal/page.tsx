import Link from 'next/link';
import { PageShell } from '../site-content';
import policies from './policies.json';

export const metadata = {
  title: 'Legal & Privacy | Hocalist',
  description: 'Hocalist policies, permissions, billing, safety and account data choices.'
};

export default function LegalPage() {
  return (
    <PageShell>
      <main className="policy-page">
        <section className="policy-hero reveal">
          <h1>Legal &amp; Privacy</h1>
          <p>Find Hocalist’s policies and learn how to manage your information and choices.</p>
        </section>
        <section className="policy-layout legal-topic-list" aria-label="Policies and account choices">
          <div className="policy-card">
          {policies.map(({ slug, path, title, lead }) => (
            <section key={slug}>
              <h2><Link href={path}>{title}</Link></h2>
              <p>{lead}</p>
            </section>
          ))}
            <section>
              <h2><Link href="/support#email-us">Email us</Link></h2>
              <p>Find the right contact option for your question or request.</p>
            </section>
          </div>
        </section>
      </main>
    </PageShell>
  );
}
