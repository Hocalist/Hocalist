// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4161/Hocalist-Android-Preview-4161.apk',
  bytes: 120890163,
  sha256: 'df40faf66d160c510de3ec1fcd751c1d5107eb5a8dba5ad350fc2e0cd68d4abe',
} as const;

export const marketplacePreviewRelease = {
  build: 4161,
  date: '22 December 2026',
  version: '1.0.0',
  sourceCommit: '9ee2b1c9a0fb711f1f0d98985adde8e9ef18cbac',
  notes: [
    'Topic swipes skip posts you have already seen in this Feed session.',
    'Posts you open by swiping do not repeat farther down the Feed.',
    'Swipe back to revisit a post you just viewed.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
