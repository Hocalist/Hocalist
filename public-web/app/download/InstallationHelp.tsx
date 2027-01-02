import { marketplacePreviewRelease as release } from '../lib/marketplace-preview-release';

export function InstallationHelp() {
  return (
    <details className="installation-help">
      <summary>Installation help</summary>
      <p>Open the downloaded APK on your phone to install Hocalist.</p>
      <p>Build {release.build} · {release.date} · {(release.arm64.bytes / 1000000).toFixed(1)} MB</p>
      <p>Requires Android 7 or later on a 32-bit or 64-bit ARM phone.</p>
      <p>For build 4002 or earlier, uninstall the old version first. Install the new version, then sign in again.</p>
    </details>
  );
}
