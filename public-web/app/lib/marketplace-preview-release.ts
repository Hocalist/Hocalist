// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4054/Hocalist-Android-Preview-4054.apk',
  bytes: 119210757,
  sha256: '7e4b24f119d48750a3616cf9bf2ef228ad3ff3d72ccb709b8aa190b99a9ba71b',
} as const;

export const marketplacePreviewRelease = {
  build: 4054,
  date: '30 November 2026',
  version: '1.0.0',
  sourceCommit: '53ce3bc8a225fd7bd7994a7b23b9e361f6c245fd',
  notes: [
    'Set up notifications when you first sign in, with controls in Settings.',
    'Choose your username and change it up to three times.',
    'Find Vehicle details, Trusted contacts, and Live meetup sharing together in Edit Profile.',
    'Preview your public store from Store options and see your plan beside My Store.',
    'Switch between Buyer and Seller mode from the More heading.',
    'Open the Notifications inbox to see what is new and download future updates.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
