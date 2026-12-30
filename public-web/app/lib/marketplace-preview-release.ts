// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4259/Hocalist-Android-4259.apk',
  bytes: 121696587,
  sha256: '699798516120255d56a1923fa7da68d0018ab3cc8354cd8607b57bab6505bf18',
} as const;

const changes = {
  build: 4259,
  sections: {
    'Home and profile photos': [
      'Home reuses recent profile photos and checks for new offers when activity arrives. Pull down to refresh at any time.',
      'Your profile photo updates when you change or remove it. Switching accounts clears saved photo lookups.',
    ],
    'Notifications': [
      'Stay on the page you’re reading when notifications refresh in the background.',
      'Marking the same notification read twice only reduces the unread count once.',
      'Your last notification list stays visible if the connection briefly drops.',
    ],
    'Chats and payments': [
      'Chats check for new messages separately from deal history. Home checks less often for invoices when no checkout is open.',
    ],
  },
} as const;
export const marketplacePreviewRelease = {
  build: 4259,
  date: '30 December 2026',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
