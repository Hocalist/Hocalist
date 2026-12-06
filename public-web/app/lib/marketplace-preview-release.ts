// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4097/Hocalist-Android-Preview-4097.apk',
  bytes: 120102935,
  sha256: 'e261b93b77612f323f1daf89daa26dfc67c8f0fe0c1261f7d61fdd335bb0e87e',
} as const;

export const marketplacePreviewRelease = {
  build: 4097,
  date: '6 December 2026',
  version: '1.0.0',
  sourceCommit: '181481a4ec297acd9de1f89c5c30d2bb56b3f398',
  notes: ['The startup update prompt now waits for Hocalist to finish opening and stays visible until you tap Download update or Later.'],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
