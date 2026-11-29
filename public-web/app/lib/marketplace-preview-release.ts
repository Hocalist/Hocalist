// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4038/Hocalist-Android-Preview-4038.apk',
  bytes: 118964453,
  sha256: '23f9f88597ef6c89c96744a41638ec770c32c2927049d8c3bccdee9ff1b4ec48',
} as const;

export const marketplacePreviewRelease = {
  date: '29 November 2026',
  version: '1.0.0',
  sourceCommit: 'f47659eedb2afe7af4ebefe32ae578972f06cd12',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
