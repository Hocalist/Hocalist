// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4112/Hocalist-Android-Preview-4112.apk',
  bytes: 120201239,
  sha256: 'c80da98b94a627eb7aed3b9cc32e170a496f0535e483fd4756e1e9c231a17f7e',
} as const;

export const marketplacePreviewRelease = {
  build: 4112,
  date: '7 December 2026',
  version: '1.0.0',
  sourceCommit: 'b4c2dee6af324272cbc31cb4dcb5314e0b2fa83c',
  notes: [
    'Upcoming meetings has redesigned cards on Buyer and Seller Home.',
    'Review change, Deals in progress, and notifications open the same meetup review with both Maps buttons and Accept or Decline.',
    'Only the person who needs to respond gets a meetup change alert.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
