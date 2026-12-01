import Link from 'next/link';
import WaitlistForm from '../WaitlistForm';
import { PageShell } from '../site-content';
import { downloadOptions } from '../lib/download-options';
import { DownloadLink } from './DownloadLink';
import { androidTestRelease } from '../lib/android-test-release';
import { MarketplacePreview } from './MarketplacePreview';
import { supportEmail } from '../support/contacts';

export const metadata = {
  title: 'Hocalist Mobile App | Early access updates',
  description: 'Hocalist Android and iOS early access updates for buyer requests, seller offers, chat coordination, and local marketplace access.'
};

const { android: playStoreUrl, ios: appStoreUrl } = downloadOptions(process.env);
const isAndroidTest = playStoreUrl === androidTestRelease.pageUrl;

export default function DownloadPage() {
  return (
    <PageShell>
      <main className="download-page">
        <section className="download-hero reveal">
          <div className="download-hero-copy">
            <p className="eyebrow">Early access updates</p>
            <h1>Your next good find.<br /><em>{playStoreUrl || appStoreUrl ? 'On your phone.' : 'Coming to your phone.'}</em></h1>
            <p>
              Describe what you want, compare seller offers, choose who to continue with, and use
              chat to coordinate the details before arranging item payment directly with the seller.
            </p>
            <div className="download-hero-actions">
              <Link className="button primary" href={playStoreUrl || appStoreUrl ? '#get-app' : '#launch-updates'}>
                {playStoreUrl || appStoreUrl ? 'Get the app' : 'Get app updates'}
              </Link>
              <Link className="button secondary" href="/how-it-works">
                Explore the process
              </Link>
            </div>
            <div className="download-status-row" aria-label="App availability">
              <span>{isAndroidTest ? `Android testing available · iOS ${appStoreUrl ? 'available' : 'coming soon'}` : playStoreUrl && appStoreUrl ? 'Android and iOS available' : playStoreUrl ? 'Android available · iOS coming soon' : appStoreUrl ? 'iOS available · Android coming soon' : 'Android and iOS planned'}</span>
              <span>Buyer requests</span>
              <span>Seller offers</span>
            </div>
          </div>
          <div className="download-phone-stage" aria-label="Hocalist mobile app preview">
            <div className="download-phone-orbit download-phone-orbit-one" aria-hidden="true" />
            <div className="download-phone-orbit download-phone-orbit-two" aria-hidden="true" />
            <div className="download-phone">
              <div className="download-phone-top">
                <span>9:41</span>
                <span>Hocalist</span>
              </div>
              <div className="download-phone-screen">
                <div className="phone-request-card">
                  <span className="status-chip success">App preview</span>
                  <h2>What do you want to buy?</h2>
                  <p>Used dining table near me, flexible pickup this week.</p>
                  <div className="phone-chip-row">
                    <span>Home</span>
                    <span>$150-$300</span>
                    <span>Nearby</span>
                  </div>
                </div>
                <div className="phone-offer-card phone-offer-card-one">
                  <strong>Sample seller offers</strong>
                  <span>Compare details before choosing</span>
                </div>
                <div className="phone-offer-card phone-offer-card-two">
                  <strong>Chat opens after selection</strong>
                  <span>Coordinate condition, timing, and handoff</span>
                </div>
                <div className="phone-bottom-bar">
                  <span />
                  <span />
                  <span />
                </div>
              </div>
            </div>
            <div className="download-float-card download-float-card-left">
              <strong>Buyer request</strong>
              <span>Post once. Let sellers respond.</span>
            </div>
            <div className="download-float-card download-float-card-right">
              <strong>Local coordination</strong>
              <span>Details happen in chat.</span>
            </div>
          </div>
        </section>

        <MarketplacePreview />
        <section id="launch-updates" className="cta-band download-cta-band">
          <h2>Be first to hear.</h2>
          <p>
            Get a note when Hocalist is ready for you. Join the launch list for app availability
            and early-access news. You can unsubscribe at any time.
          </p>
          <WaitlistForm />
          <div>
            <Link className="button secondary" href={supportEmail('general')}>
              Email launch updates
            </Link>
            <Link className="button secondary" href="/support">
              Contact support
            </Link>
          </div>
        </section>
        <section id="get-app" className="download-panel">
          <article className="reveal">
            <span className="status-chip">Android</span>
            <h2>Android app</h2>
            <p>
              Android availability gives buyers and sellers a mobile-first way to post requests,
              review offers, and coordinate locally.
            </p>
            {playStoreUrl ? (
              <>
                <DownloadLink href={isAndroidTest ? '/download/android' : playStoreUrl} platform="android">{playStoreUrl.includes('play.google.com') ? 'Get it on Google Play' : 'Download Android test app'}</DownloadLink>
                {isAndroidTest && <p className="store-availability">
                  Testing build · {androidTestRelease.date} · {(androidTestRelease.bytes / 1000000).toFixed(1)} MB.
                  {' '}For 64-bit Android phones running Android 7 or later. Download the APK, then open it on your Android phone to install.
                  {' '}This is an early-access test app, not a Google Play release. Payments remain in test mode.
                  {' '}Includes optional usage analytics, off by default.
                </p>}
              </>
            ) : (
              <p className="store-availability">Not available to download yet. Store links appear here once the listing is live.</p>
            )}
          </article>
          <article className="reveal delay-1">
            <span className="status-chip gold">iOS</span>
            <h2>iOS app</h2>
            <p>
              iOS availability keeps the same request-led marketplace experience available for
              Apple device users.
            </p>
            {appStoreUrl ? (
              <DownloadLink href={appStoreUrl} platform="ios">{appStoreUrl.includes('testflight.apple.com') ? 'Join iOS testing' : 'Download on the App Store'}</DownloadLink>
            ) : (
              <p className="store-availability">Not available to download yet. Store links appear here once the listing is live.</p>
            )}
          </article>
          <article className="reveal delay-2">
            <span className="status-chip success">Launch updates</span>
            <h2>Buyer and seller availability</h2>
            <p>
              Buyers can post requests and compare offers, while sellers can use plans, credits,
              and profile features to respond to local demand.
            </p>
          </article>
        </section>
        <section className="download-flow-section reveal">
          <div>
            <p className="eyebrow">Request-led marketplace</p>
            <h2>Hocalist is designed around the buyer request, not a product cart.</h2>
          </div>
          <ol>
            <li>Post what you want and the details sellers need.</li>
            <li>Compare seller responses and choose who to continue with.</li>
            <li>Use chat to coordinate condition, timing, and local handoff details.</li>
          </ol>
        </section>

      </main>
    </PageShell>
  );
}
