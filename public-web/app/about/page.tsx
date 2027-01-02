import Link from 'next/link';
import EditorialAccent from '../EditorialAccent';
import { PageShell } from '../site-content';

export const metadata = {
  title: 'About us',
  description: 'Meet Hocalist, a local marketplace where buyers post what they need and nearby sellers make offers.',
  alternates: { canonical: '/about' }
};

export default function AboutPage() {
  return (
    <PageShell>
      <main>
        <section className="subpage-hero editorial-hero">
          <EditorialAccent />
          <p className="eyebrow">About us</p>
          <h1>We’re <em>Hocalist.</em></h1>
          <p>
            We built Hocalist to make it easier for neighbors to find each other.
            Buyers can ask for what they need, and local sellers can find customers
            looking for what they already offer.
          </p>
        </section>
        <section className="page-section">
          <h2>It starts with a request.</h2>
          <p>
            Say you need a bike for your commute. You share your budget and what
            matters to you. Nearby sellers send offers, and you choose who to talk to.
          </p>
          <p>
            For a local bike shop, that request is a chance to help a new customer
            and earn a recommendation to their friends.
          </p>
          <Link className="button primary" href="/download">Download the app</Link>
        </section>
      </main>
    </PageShell>
  );
}
