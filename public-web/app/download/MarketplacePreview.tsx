import { marketplacePreviewRelease as release } from '../lib/marketplace-preview-release';
import { DownloadLink } from './DownloadLink';

export function MarketplacePreview() {
  return (
    <section id="marketplace-preview" className="marketplace-preview-section" aria-labelledby="marketplace-preview-title">
      <div>
        <span className="status-chip">Android</span>
        <h2 id="marketplace-preview-title">Get the latest Hocalist update.</h2>
        <p>Use the new Feed to share buying and selling advice, browse photos, and reply to Community posts.</p>
        <p className="store-availability">Build {release.build} · {release.date}.</p>
      </div>
      <div className="marketplace-preview-install">
        <h3>Install Hocalist</h3>
        <p>Open the downloaded file on your phone to install it.</p>
        <div className="marketplace-preview-actions">
          <DownloadLink href="/download/android-preview" platform="android">Download Android APK</DownloadLink>
        </div>
        <p className="store-availability">{(release.arm64.bytes / 1000000).toFixed(1)} MB · 32-bit and 64-bit ARM phones · Android 7 or later.</p>
        <p className="store-availability">If you have Hocalist build 4002 or earlier, uninstall it before installing this version, then sign in again.</p>
      </div>
    </section>
  );
}
