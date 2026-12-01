// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4072/Hocalist-Android-Preview-4072.apk',
  bytes: 119381703,
  sha256: 'cb32e14c92383e05b37981ed19692123c6dbb2fbf2bdd5524b2c199deed6b5d2',
} as const;

export const marketplacePreviewRelease = {
  build: 4072,
  date: '1 December 2026',
  version: '1.0.0',
  sourceCommit: 'bd4812d94e20063649538aa56fe91f41812fbcc7ca6d',
  notes: [
    'Search the marketplace from the magnifying glass next to notifications.',
    'Choose a support topic to send your question to the right inbox label.',
    'Request account deletion from Legal & Privacy and confirm it by email.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
