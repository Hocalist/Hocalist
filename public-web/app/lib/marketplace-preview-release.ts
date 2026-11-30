// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4049/Hocalist-Android-Preview-4049.apk',
  bytes: 119210677,
  sha256: '4b6d63df9d6eba77a32fa947f5e08781ca8314d113477c25d74f461929b4b64e',
} as const;

export const marketplacePreviewRelease = {
  build: 4049,
  date: '30 November 2026',
  version: '1.0.0',
  sourceCommit: 'e18b9478ad78a033730768d77f7a5a3b92456d84',
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
