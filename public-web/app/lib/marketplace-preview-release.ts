// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4061/Hocalist-Android-Preview-4061.apk',
  bytes: 119249239,
  sha256: '9b2f980b942d0955408ed0fdb1d0efe6b077535423402fae9b42875ec7226333',
} as const;

export const marketplacePreviewRelease = {
  build: 4061,
  date: '1 December 2026',
  version: '1.0.0',
  sourceCommit: '371cca744f1a592925e34fa27d2bde161b053fe5',
  notes: ['Find Hocalist policies, permissions, and account data options in Legal & Privacy.'],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
