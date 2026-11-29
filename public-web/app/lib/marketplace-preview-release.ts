// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4027/Hocalist-Android-Preview-4027.apk',
  bytes: 118783961,
  sha256: 'b29012285be943173631d8df69220afdb59ba39770cae5d6124f813b039bf121',
} as const;

export const marketplacePreviewRelease = {
  date: '29 November 2026',
  version: '1.0.0',
  sourceCommit: 'a04322abc960b6fd0a9de54d5f0532e7f7c03287',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
