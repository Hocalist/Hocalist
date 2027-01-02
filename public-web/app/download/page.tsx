import Link from 'next/link';
import WaitlistForm from '../WaitlistForm';
import { PageShell } from '../site-content';
import { downloadOptions } from '../lib/download-options';
import { androidTestRelease } from '../lib/android-test-release';
import { supportEmail } from '../support/contacts';
import { DownloadDemo } from './DownloadDemo';
import { MarketplacePreview } from './MarketplacePreview';

export const metadata = {
  title: 'Download the Hocalist app',
  description: 'Download Hocalist for Android or sign up for iOS updates. Set your budget, compare local offers and find nearby buyers.',
  alternates: { canonical: '/download' }
};

export default function DownloadPage() {
  const { android, ios } = downloadOptions(process.env);
  const apk = android === androidTestRelease.pageUrl;

  return (
    <PageShell>
      <main className="download-page">
        <DownloadDemo android={apk ? '/download/android' : android} ios={ios} apk={apk} />
        <section id="launch-updates" className="cta-band download-cta-band">
          <h2>{!ios && android ? 'Get iOS updates' : 'Get app updates'}</h2>
          <p>Sign up for news about Hocalist’s availability. You can unsubscribe at any time.</p>
          <WaitlistForm />
          <div>
            <Link className="button secondary" href={supportEmail('general')}>Email launch updates</Link>
            <Link className="button secondary" href="/support">Contact support</Link>
          </div>
        </section>
        {apk && <MarketplacePreview />}
      </main>
    </PageShell>
  );
}
