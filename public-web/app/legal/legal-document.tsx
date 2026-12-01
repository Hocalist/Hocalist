import Link from 'next/link';
import { notFound } from 'next/navigation';
import { PolicyPage } from '../site-content';
import { supportAction, supportEmail, supportTopics } from '../support/contacts';
import policies from './policies.json';

export function LegalDocument({ slug }: { slug: string }) {
  const policy = policies.find((item) => item.slug === slug);
  if (!policy) notFound();
  const action = slug === 'account-data'
    ? supportAction('deletion')
    : slug === 'community-safety' ? supportAction('intimateImage') : null;

  return (
    <PolicyPage
      title={policy.title}
      lead={policy.lead}
      updated={`Version ${policy.version}`}
      sections={policy.sections}
      actions={
        <>
          <Link href="/legal">All Legal &amp; Privacy topics</Link>
          {supportTopics.filter(({ id }) => policy.support.includes(id)).map((topic) => (
            <a key={topic.id} href={supportEmail(topic.id)}>{topic.title}</a>
          ))}
          {action && <a href={action.href}>{action.title}</a>}
          {slug === 'billing-refunds' && (
            <Link href="/billing">Manage or cancel your subscription</Link>
          )}
        </>
      }
    />
  );
}
