// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4127/Hocalist-Android-Preview-4127.apk',
  bytes: 120479903,
  sha256: '1571d37a4c15a22cb6e7eac1c3cd4a97c1b76ba803ff73090f1a763b911ce917',
} as const;

export const marketplacePreviewRelease = {
  build: 4127,
  date: '20 December 2026',
  version: '1.0.0',
  sourceCommit: 'bd71434d4e5732e36ebb33b9a81857f056f4e0e5',
  notes: [
    'Chat now explains when Share meetup details is unavailable.',
    'Chat now explains when Reschedule meetup is unavailable.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
