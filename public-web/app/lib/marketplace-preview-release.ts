// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4046/Hocalist-Android-Preview-4046.apk',
  bytes: 118997633,
  sha256: '40ab370af739e5d8c3d66939d660aa21d9204e30e8a2f60a054929c7bd7c6fe1',
} as const;

export const marketplacePreviewRelease = {
  build: 4046,
  date: '30 November 2026',
  version: '1.0.0',
  sourceCommit: 'ee604bd809e2a432725142bb7bb8f671d92fb0a8',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
