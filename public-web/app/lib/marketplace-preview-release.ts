// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4116/Hocalist-Android-Preview-4116.apk',
  bytes: 120447135,
  sha256: '12c1ec5daa218c42bb88763e4be97cf51662fce4410278aad04ec1f80764c0f8',
} as const;

export const marketplacePreviewRelease = {
  build: 4116,
  date: '7 December 2026',
  version: '1.0.0',
  sourceCommit: '11d77e5d7c4949fb36b97d298f0068736041b6aa',
  notes: [
    'Buyer and Seller Home can reuse recent dashboard data and photo thumbnails on reopen.',
    'Retry on a failed Home photo reloads that picture from the card.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
