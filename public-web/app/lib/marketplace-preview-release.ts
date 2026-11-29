// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4030/Hocalist-Android-Preview-4030.apk',
  bytes: 118833129,
  sha256: '44f70145c792f8bdd148308ccdff8d3144139907459991d330f997bdcd175d8c',
} as const;

export const marketplacePreviewRelease = {
  date: '29 November 2026',
  version: '1.0.0',
  sourceCommit: '5d29243c4ddb44bf0126f3f80a91c0b9027ce245',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
