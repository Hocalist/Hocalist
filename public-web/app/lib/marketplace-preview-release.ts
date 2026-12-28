// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4250/Hocalist-Android-4250.apk',
  bytes: 121565235,
  sha256: '5f2e8d0253baa3ee9009b4b1808f1455726a8018efe435a0b268e95d187d5445',
} as const;

const changes = {
  build: 4250,
  sections: {
    'Payment links in My Store': [
      'Create a payment link from a product or service listing, or scroll through your saved links and attach one.',
      'Tap the info icon in Checkout link to see the formats for Stripe, Square and PayPal Business. Tap a provider to fill in the start of the link.',
      'Tap Open to visit your provider. Hocalist asks before you leave so you can return and paste the link.',
      'Review the price before attaching a link. If the amount differs, you can choose whether to change your listing price.',
    ],
    'Finish a draft later': [
      'Type a link name to save a private draft on this device. If the app closes, you can finish the link from Home when you reopen it.',
      'Tap Finish later to keep a reminder on Home. You can also resume from Saved payment links or discard the draft.',
      'If you started from a listing, use Continue listing in My Store to review it before publishing.',
    ],
  },
} as const;

export const marketplacePreviewRelease = {
  build: 4250,
  date: '28 December 2026',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
