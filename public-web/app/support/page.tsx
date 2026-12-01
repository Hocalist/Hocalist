import Link from 'next/link';
import { PageShell } from '../site-content';
import { supportAction, supportEmail, supportTopics } from './contacts';

export const metadata = {
  title: 'Contact Hocalist Support',
  description: 'Get help with your Hocalist account, billing, privacy, safety, or legal notices.'
};

export default function SupportPage() {
  const imageRemoval = supportAction('intimateImage');
  const deletion = supportAction('deletion');

  return (
    <PageShell>
      <main className="support-page">
        <section className="support-hero">
          <div className="support-hero-copy support-hero-full">
            <h1>Help &amp; support</h1>
            <p>Choose a topic to open a draft in your email app. Add your message, then send it to Hocalist.</p>
          </div>
        </section>
        <section className="support-topic-section" aria-labelledby="email-us">
          <div className="support-section-heading">
            <h2 id="email-us">Email us</h2>
          </div>
          <div className="support-topic-grid">
            {supportTopics.map((topic) => (
              <article className="support-topic-card" id={topic.id} key={topic.id}>
                <h3><a className="text-link" href={supportEmail(topic.id)}>{topic.title}</a></h3>
                <p>{topic.description}</p>
                {topic.id === 'legal' && <p>Use this option to ask for current mailing details for written notices.</p>}
              </article>
            ))}
          </div>
        </section>
        <section className="support-link-band" aria-labelledby="common-requests">
          <div>
            <h2 id="common-requests">Common requests</h2>
            <p>For immediate danger, contact local emergency services.</p>
          </div>
          <div className="support-link-actions">
            <a className="button secondary" href={deletion.href}>{deletion.title}</a>
            <Link className="button secondary" href="/billing">Manage or cancel your subscription</Link>
            <a className="button secondary" href={imageRemoval.href}>{imageRemoval.title}</a>
          </div>
        </section>
      </main>
    </PageShell>
  );
}
