// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4088/Hocalist-Android-Preview-4088.apk',
  bytes: 119791619,
  sha256: '540ec9c2dfc97685293f1c0e73c4bca3039ee0bc0523717d79cb68e534ee843a',
} as const;

export const marketplacePreviewRelease = {
  build: 4088,
  date: '5 December 2026',
  version: '1.0.0',
  sourceCommit: 'e7cdaf76ddd57257063ebf7b09ed2a0ec265aa77',
  notes: [
    'Get notified when Hocalist Support replies to or resolves your report. Tap the alert to open your case.',
    'Hocalist clears its Android alerts when you sign out.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
