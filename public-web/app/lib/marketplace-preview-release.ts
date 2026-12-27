// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4246/Hocalist-Android-4246.apk',
  bytes: 121450487,
  sha256: 'b501df8acc26c9297adc573cc56165b0d9384e29a832f1b7f4971ab0e5512de8',
} as const;

const changes = {
  build: 4246,
  sections: {
    'Voice and video calls': [
      'Incoming calls use your phone’s ringtone while Hocalist is open. Silent mode and Do Not Disturb keep calls quiet.',
      'Soft rings pulse around the other person’s photo or initials while you wait for an answer. The animation respects reduced motion.',
      'Tap Mute ring to silence the outgoing tone on your phone. Tap Hear ring to resume it.',
      'The call timer starts when you connect. Only the digits change as the seconds pass.',
      'Fixed a blank screen that could appear when closing a call. You can return to chat even if you tap Close twice.',
    ],
  },
} as const;

export const marketplacePreviewRelease = {
  build: 4246,
  date: '27 December 2026',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
