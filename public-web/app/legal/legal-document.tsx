import Link from 'next/link';
import { notFound } from 'next/navigation';
import { PolicyPage } from '../site-content';
import policies from './policies.json';

export function LegalDocument({ slug }: { slug: string }) {
  const policy = policies.find((item) => item.slug === slug);
  if (!policy) notFound();

  return (
    <PolicyPage
      title={policy.title}
      lead={policy.lead}
      updated={`Version ${policy.version}`}
      sections={policy.sections}
      actions={
        <>
          <Link href="/legal">All Legal &amp; Privacy topics</Link>
          {slug === 'account-data' && (
            <a href="mailto:privacy@hocalist.com?subject=Hocalist%20account%20deletion%20request">
              Request account deletion by email
            </a>
          )}
        </>
      }
    />
  );
}
