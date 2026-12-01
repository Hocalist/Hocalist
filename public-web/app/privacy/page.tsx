import { LegalDocument } from '../legal/legal-document';

export const metadata = {
  title: 'Privacy Policy | Hocalist',
  description: 'How Hocalist collects, uses and shares data.'
};

export default function PrivacyPage() {
  return <LegalDocument slug="privacy" />;
}
