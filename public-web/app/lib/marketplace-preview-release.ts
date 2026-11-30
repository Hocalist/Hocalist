// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4053/Hocalist-Android-Preview-4053.apk',
  bytes: 119210681,
  sha256: '06e436c3006634b9e9d6bdeb160bdcff83eda9b1604ab560c019576817255225',
} as const;

export const marketplacePreviewRelease = {
  build: 4053,
  date: '30 November 2026',
  version: '1.0.0',
  sourceCommit: 'ed0a73152cbffa6ab27784d99fd0ee20c8ef6123',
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
