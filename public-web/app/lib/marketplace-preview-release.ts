// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4228/Hocalist-Android-4228.apk',
  bytes: 121302399,
  sha256: '6ad07dda8e222df3b8bee47cc39a3eef84da062e62e62f66c1740b879e91efe3',
} as const;

export const marketplacePreviewRelease = {
  build: 4228,
  date: '26 December 2026',
  version: '1.0.0',
  notes: [
    'Swipe through Store photos, save listings and open seller checkout.',
    'Check the provider and total, and report broken links in Store or invoice chat.',
    'See the AI safety notice and track listing reviews in Store.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
