import { LegalDocument } from '../legal/legal-document';

export const metadata = {
  title: 'Terms of Service | Hocalist',
  description: 'Hocalist marketplace terms for buyers and sellers.'
};

export default function TermsPage() {
  return <LegalDocument slug="terms" />;
}
