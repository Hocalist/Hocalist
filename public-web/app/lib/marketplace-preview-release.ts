// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4075/Hocalist-Android-Preview-4075.apk',
  bytes: 119398395,
  sha256: '25cc0c85c38d2aabde164c919e7cd73509d527558ae81d74fcaa49f0b289869e',
} as const;

export const marketplacePreviewRelease = {
  build: 4075,
  date: '3 December 2026',
  version: '1.0.0',
  sourceCommit: '8b30d833e8505c87a6e827fc011c7b862f6d827c',
  notes: [
    'Account deletion explains what to do after you sign back in from email.',
    'Account deletion status refreshes after you confirm the request.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
