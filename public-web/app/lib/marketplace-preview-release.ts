// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4260/Hocalist-Android-4260.apk',
  bytes: 121697015,
  sha256: '0f0163bf8f30cc7cd4a1d00254b2b0d60e3d2ae9bf781d34481976f48e7a4558',
} as const;

const changes = {
  build: 4260,
  sections: {
    'Updated terms and privacy': [
      'Review and accept the updated policies at your next sign-in. New users review them before setting up a profile.',
      'The policies explain what a public request preview can show and which details stay private.',
    ],
  },
} as const;
export const marketplacePreviewRelease = {
  build: 4260,
  date: '1 January 2027',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
