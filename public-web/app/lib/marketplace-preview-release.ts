// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4100/Hocalist-Android-Preview-4100.apk',
  bytes: 120119323,
  sha256: '5c23a03041a2c9e1d2c8d723c813bee85ca5ddc351be0dc28e01e8aaf12044ff',
} as const;

export const marketplacePreviewRelease = {
  build: 4100,
  date: '6 December 2026',
  version: '1.0.0',
  sourceCommit: 'afadef8e1febc947a80ee47e707cb310e4064194',
  notes: [
    'Deals in progress shows Pending Approval when a seller proposes a change.',
    'Deal Details shows the proposed changes and includes Maps buttons for meetup locations.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
