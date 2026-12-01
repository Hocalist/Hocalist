// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4060/Hocalist-Android-Preview-4060.apk',
  bytes: 119249239,
  sha256: 'b45103f06900dc88ef6e41e0ab2ce7b73b7d259a4b244336b4cee9f4eb02f9fe',
} as const;

export const marketplacePreviewRelease = {
  build: 4060,
  date: '1 December 2026',
  version: '1.0.0',
  sourceCommit: '479b3e032ce5f6a30d57b61282ebcdd124db4df6',
  notes: ['Find Hocalist policies, permissions, and account data options in Legal & Privacy.'],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
