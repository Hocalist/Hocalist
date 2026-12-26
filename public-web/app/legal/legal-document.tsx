import Link from 'next/link';
import { notFound } from 'next/navigation';
import { PolicyPage } from '../site-content';
import { supportAction, supportEmail, supportTopics } from '../support/contacts';
import policies from './policies.json';

// The signed Android app bundles policies.json. Keep its policy version intact
// and publish the more detailed website disclosure as a separate clarification.
const listingPhotoNotice = {
  title: 'How we check listing photos',
  body: [
    'When AI screening is active, we show you a notice before you submit a new listing, an edit or a resubmission. For that version, Hocalist may send the title, description and photos to OpenAI to check for unsafe or prohibited content and compare each photo with the item you describe.',
    'We use smaller copies of the photos for the comparison. Matching listings can be approved automatically after the safety checks pass. If a photo appears to show a different item, the description is too vague or a check fails, our team reviews the listing before buyers can see it.',
    'Submissions from older app versions that lack the notice go to our team for review without sending their text or photos to OpenAI. AI can make mistakes. Please report inappropriate listings to Hocalist.',
  ],
};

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
      sections={slug === 'privacy' ? [...policy.sections, listingPhotoNotice] : policy.sections}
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
