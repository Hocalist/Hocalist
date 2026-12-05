// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4077/Hocalist-Android-Preview-4077.apk',
  bytes: 119726083,
  sha256: 'fd8fca0b59afbba80baa394f446647d83ce71b00af6cbc313884c528ad04532d',
} as const;

export const marketplacePreviewRelease = {
  build: 4077,
  date: '5 December 2026',
  version: '1.0.0',
  sourceCommit: '58c91a62cb972dcbbfd3b9c861198b2b784ee9ca',
  notes: [
    'Scroll directly on the text in Legal & Privacy. Press and hold to select and copy text.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
