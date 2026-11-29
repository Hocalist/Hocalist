// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4043/Hocalist-Android-Preview-4043.apk',
  bytes: 118997633,
  sha256: '9578284e1518ca8419cb3be98b9f28de276a8f2cb196d25f79f60abf09d01f95',
} as const;

export const marketplacePreviewRelease = {
  build: 4043,
  date: '29 November 2026',
  version: '1.0.0',
  sourceCommit: '272fa5972cce317937b4fe438c17120320b5db61',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
