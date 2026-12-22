// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4159/Hocalist-Android-Preview-4159.apk',
  bytes: 120873779,
  sha256: '02537e0f5671f092364960f59149236e6264bab1a8d50fb07a97971fd4806321',
} as const;

export const marketplacePreviewRelease = {
  build: 4159,
  date: '22 December 2026',
  version: '1.0.0',
  sourceCommit: 'df5585312ee6a575d30c50dd9dc5584d1f75959e',
  notes: [
    'Community has a refreshed layout with white cards and clearer topic labels.',
    'Swipe across a post headline to see another post on the same topic.',
    'Posts fade between each other and resize smoothly when a photo appears or disappears.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
