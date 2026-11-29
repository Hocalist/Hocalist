// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4029/Hocalist-Android-Preview-4029.apk',
  bytes: 118833113,
  sha256: '4f81cb282124ad4f06069b141cb99fc3c8cd3a550d682c2ae90388e2b5e4d04b',
} as const;

export const marketplacePreviewRelease = {
  date: '29 November 2026',
  version: '1.0.0',
  sourceCommit: 'f9cc7f28d1b3f9effc06a1031ccacceb5ea08d9b',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
