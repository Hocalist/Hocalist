// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4040/Hocalist-Android-Preview-4040.apk',
  bytes: 118980837,
  sha256: 'aa992054a84d30868b63318173f58b4e3b271ad0c3bd3556988961afd2d03924',
} as const;

export const marketplacePreviewRelease = {
  build: 4040,
  date: '29 November 2026',
  version: '1.0.0',
  sourceCommit: 'd297ce4ef035af93d164d3197729cd1b4182f5c0',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
