import Link from 'next/link';
import Image from 'next/image';
import { MobileMenu } from './MobileMenu';

export const siteNav = [
  { href: '/how-it-works', label: 'How it works' },
  { href: '/local-buyers', label: 'Find Local Buyers' },
  { href: '/#discover', label: 'What can I find?' },
  { href: '/#sellers', label: 'For sellers' },
  { href: '/blog', label: 'Blog' }
];

export const legalNav = [
  { href: '/legal', label: 'Legal & Privacy' },
  { href: '/terms', label: 'Terms' },
  { href: '/privacy', label: 'Privacy' },
  { href: '/refund-cancellation', label: 'Refund & cancellation' },
  { href: '/safety', label: 'Safety guidance' },
  { href: '/download', label: 'App updates' }
];

export const sellerPlanUrl = process.env.NEXT_PUBLIC_SELLER_PLAN_URL || '';

const headerCtas = [
  { href: '/download#launch-updates', label: 'Get app updates' },
  { href: '/dashboard', label: 'Log in / Sign up' }
];

export function SiteHeader() {
  return (
    <header className="site-header">
      <Link aria-label="Hocalist home" className="brand-link" href="/">
        <Image className="brand-wordmark" src="/brand/hocalist-concept-wordmark.png" width={156} height={66} alt="Hocalist Reverse Marketplace" unoptimized priority />
      </Link>
      <nav aria-label="Primary navigation" className="desktop-nav">
        {siteNav.map((item) => (
          <Link href={item.href} key={item.href}>
            {item.label}
          </Link>
        ))}
      </nav>
      <MobileMenu ctaItems={headerCtas} navItems={siteNav} />
      <div className="header-actions">
        <Link className="ghost-link" href="/dashboard">
          Log in / Sign up
        </Link>
        <Link className="button primary small" href="/download">
          Get app updates <span aria-hidden="true">↗</span>
        </Link>
      </div>
    </header>
  );
}

export function SiteFooter() {
  return (
    <footer className="site-footer">
      <div className="footer-grid">
        <div>
          <Link className="brand-link footer-brand" href="/">
            <Image className="brand-wordmark footer-wordmark" src="/brand/hocalist-concept-wordmark.png" width={156} height={66} alt="Hocalist Reverse Marketplace" unoptimized />
          </Link>
          <p>
            Hocalist helps buyers post local requests, compare seller offers, choose who to
            continue with, and coordinate the deal details directly.
          </p>
          <p className="fine-print">
            Sellers can use plans, credits, and profile tools to respond to active local demand.
          </p>
        </div>
        <FooterColumn title="Meet Hocalist" links={[...siteNav, {href:'/#requests',label:'Preview requests'}, {href:'/pricing',label:'Seller plans'}]} />
        <FooterColumn title="The important things" links={legalNav} />
        <div>
          <h2>Keep in touch</h2>
          <Link href="/support">Help & support</Link>
          <Link href="/billing">Seller billing</Link>
          <Link href="/download">App availability</Link>
          <Link href="/support#legal">Copyright &amp; legal notices</Link>
          <p className="fine-print">We aim to respond within 2 business days.</p>
        </div>
      </div>
      <div className="footer-bottom">
        <span>(c) 2026 Hocalist. All rights reserved.</span>
        <span>Buyer requests, seller offers, chat coordination, and item payment arranged by users.</span>
      </div>
    </footer>
  );
}

function FooterColumn({
  title,
  links
}: {
  title: string;
  links: Array<{ href: string; label: string }>;
}) {
  return (
    <div>
      <h2>{title}</h2>
      <ul>
        {links.map((link) => (
          <li key={link.href}>
            <Link href={link.href}>{link.label}</Link>
          </li>
        ))}
      </ul>
    </div>
  );
}

export function SellerPlanLink({
  children,
  className = 'button primary'
}: {
  children: React.ReactNode;
  className?: string;
}) {
  if (sellerPlanUrl) {
    return (
      <a className={className} href={sellerPlanUrl}>
        {children}
      </a>
    );
  }

  return (
    <Link className={className} href="/pricing#seller-plans">
      {children}
    </Link>
  );
}

export function PageShell({ children }: { children: React.ReactNode }) {
  return (
    <div className="illustrated-site">
      <SiteHeader />
      {children}
      <SiteFooter />
    </div>
  );
}

export function SectionIntro({
  eyebrow,
  title,
  body,
  align = 'center'
}: {
  eyebrow: string;
  title: string;
  body: string;
  align?: 'center' | 'left';
}) {
  return (
    <div className={`section-intro ${align === 'left' ? 'left' : ''}`}>
      <p className="eyebrow">{eyebrow}</p>
      <h2>{title}</h2>
      <p>{body}</p>
    </div>
  );
}

export function OfflineNotice({ compact = false }: { compact?: boolean }) {
  return (
    <aside className={`offline-notice ${compact ? 'compact' : ''}`}>
      <span aria-hidden="true">!</span>
      <div>
        <strong>Pay the seller directly</strong>
        <p>
          Buyers can pay in person or use an invoice from a Pro or Elite seller.
          The seller’s payment provider handles invoice payments.
        </p>
      </div>
    </aside>
  );
}

export function MarketplaceSnapshot() {
  return (
    <div aria-label="Hocalist marketplace model" className="marketplace-snapshot">
      <div className="snapshot-header">
        <span>Marketplace model</span>
        <strong>Buyer + seller coordination</strong>
      </div>
      <dl>
        <div>
          <dt>Buyers</dt>
          <dd>Post what they want, compare offers, choose a seller, and chat.</dd>
        </div>
        <div>
          <dt>Sellers</dt>
          <dd>Respond to buyer requests, manage offers, and build a local profile.</dd>
        </div>
        <div>
          <dt>Seller billing</dt>
          <dd>Used for seller plans, credits, promoted visibility, and marketplace tools.</dd>
        </div>
        <div>
          <dt>Item payment</dt>
          <dd>Arranged directly between buyer and seller after inspection and agreement.</dd>
        </div>
      </dl>
    </div>
  );
}

export const pricingPlans = [
  {
    name: 'Free',
    price: '$0',
    cadence: 'USD / month',
    summary: 'For sellers who want to start without a monthly subscription.',
    features: ['10 offers per week', '1 Store listing', '3 complimentary leads per month', 'Includes in-app ads'],
    action: 'Get Hocalist'
  },
  {
    name: 'Pro Seller',
    price: '$15',
    cadence: 'USD / month',
    summary: 'For active local sellers who need more buyer-request visibility and offer tools.',
    features: [
      '50 offers per week',
      'Up to 15 Store listings',
      '10 complimentary leads per month',
      '3 protected withdrawals per month',
      'Invoices, saved customers and recommendations',
      'Ad-free access'
    ],
    action: 'Request early seller access',
    featured: true
  },
  {
    name: 'Elite Seller',
    price: '$30',
    cadence: 'USD / month',
    summary: 'For sellers who need higher targeting and Store listing limits.',
    features: [
      '100 offers per week',
      'Up to 50 Store listings',
      '20 complimentary leads per month',
      '5 protected withdrawals per month',
      'Invoices, saved customers and recommendations',
      'Customer insights and ad-free access'
    ],
    action: 'Contact seller support'
  }
];

export const faqItems = [
  {
    question: 'When can I withdraw an offer?',
    answer: 'Pro and Elite sellers can withdraw before both parties confirm the meetup or checkout starts. Protection applies automatically while benefits remain. A used complimentary lead stays used. For paid offers, withdraw within 24 hours of your first reply or confirmation to avoid fees. After that or when benefits run out, normal fees apply. Benefits reset on the first of each month in UTC. Free sellers cannot withdraw offers.'
  },
  {
    question: 'When can buyers withdraw rewards?',
    answer: 'New rewards stay pending for 30 days after PIN confirmation. A seller dispute holds that seller’s share. A sale dispute holds the whole reward until resolved. Only available rewards count toward the $20 minimum. A $20 withdrawal pays $17.50 after the $2.50 fee. Earlier rewards keep their original terms.'
  },
  {
    question: 'What am I paying Hocalist for?',
    answer:
      'Sending offers is free. Your first reply or confirmation uses a complimentary lead for eligible requests up to $100 or commits the fee based on the buyer’s maximum budget. Paid leads use HocaCredits at $2 per HC. Check Plans & credits for your current rates.'
  },
  {
    question: 'Does Hocalist process item payments?',
    answer:
      'No. Buyers pay sellers directly. For an invoice, the buyer pays through the seller’s provider before sharing the purchase PIN.'
  },
  {
    question: 'Can I cancel my seller plan?',
    answer:
      'Seller subscriptions can be cancelled according to the account billing terms shown during the seller plan flow.'
  },
  {
    question: 'Are seller credits refundable?',
    answer:
      'Unused credits or promotional fees are reviewed according to the seller product purchased. Used credits and consumed promotional placements are generally not refundable.'
  }
];

export const policyUpdated = 'Last updated: July 8, 2026';

export function PolicyPage({
  title,
  lead,
  sections,
  updated = policyUpdated,
  actions
}: {
  title: string;
  lead: string;
  sections: Array<{ title: string; body: string[] }>;
  updated?: string;
  actions?: React.ReactNode;
}) {
  return (
    <PageShell>
      <main className="policy-page">
        <section className="policy-hero reveal">
          <p className="eyebrow">{updated}</p>
          <h1>{title}</h1>
          <p>{lead}</p>
          {actions && <nav className="policy-toc" aria-label="Policy options">{actions}</nav>}
        </section>
        <section className="policy-layout">
          <aside className="policy-toc" aria-label={`${title} sections`}>
            {sections.map((section) => (
              <a href={`#${slugify(section.title)}`} key={section.title}>
                {section.title}
              </a>
            ))}
          </aside>
          <article className="policy-card">
            {sections.map((section) => (
              <section id={slugify(section.title)} key={section.title}>
                <h2>{section.title}</h2>
                {section.body.map((paragraph) => (
                  <p key={paragraph}>{paragraph}</p>
                ))}
              </section>
            ))}
          </article>
        </section>
      </main>
    </PageShell>
  );
}

function slugify(value: string) {
  return value.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '');
}
