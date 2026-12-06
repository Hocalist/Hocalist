// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4094/Hocalist-Android-Preview-4094.apk',
  bytes: 120102939,
  sha256: '66f932452864f8da52a0bb2adc6baf3b182fe511774ed20f4f1b706e06807dc3',
} as const;

export const marketplacePreviewRelease = {
  build: 4094,
  date: '6 December 2026',
  version: '1.0.0',
  sourceCommit: '8cc82a88e7c5eac17e15ab55990aa0531b60b67b',
  notes: [
    'Swipe through Deals in progress on Buyer and Seller Home, with more space between sections.',
    'Tap any deal photo for a full-screen gallery. Buyers can tap Accept Offer to review the meetup, or press and hold for reschedule and decline options.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
