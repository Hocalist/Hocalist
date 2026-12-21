// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4153/Hocalist-Android-Preview-4153.apk',
  bytes: 120791859,
  sha256: 'ce138da948b64dd70bcd2445708f30ba10e524ee234368c87e4aa54fd912061f',
} as const;

export const marketplacePreviewRelease = {
  build: 4153,
  date: '21 December 2026',
  version: '1.0.0',
  sourceCommit: '7878567b40d88f83380d6f603cfcdc8fae7cc32f',
  notes: [
    'Open the new Feed to read and share Community posts, photos, and replies.',
    'Press and hold New post to open your saved posts and post history.',
    'Report a Community post or reply and follow your case in Your cases.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
