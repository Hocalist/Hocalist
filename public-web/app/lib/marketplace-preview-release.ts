// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4228/Hocalist-Android-4228.apk',
  bytes: 121302399,
  sha256: '6ad07dda8e222df3b8bee47cc39a3eef84da062e62e62f66c1740b879e91efe3',
} as const;

const changes = {
  build: 4228,
  sections: {
    'Shopping in Store': [
      'Tap a product card for details, then swipe through all its photos.',
      'Bookmark a product or service from its details. Find it again in Saved.',
      'Press and hold a photo to save the listing or report the listing or seller.',
    ],
    'Seller checkout': [
      'Tap Buy on a card or in the details. Check the total and provider before leaving Hocalist.',
      'Sellers can attach Stripe, PayPal or Square checkout links to listings.',
      'Hocalist checks the provider and checkout address. Report broken links in Store or invoice chat.',
      'The seller’s provider handles payment and sale disputes.',
    ],
    'Listing approvals': [
      'Before posting, editing or resubmitting, read the AI notice and open the Privacy Policy from there.',
      'AI checks for prohibited items and compares each photo with the listing description.',
      'Listings that pass can be approved automatically. Uncertain cases, mismatches and failed checks go to our team.',
      'Only the newest version can be approved. Follow its status in Store without reopening it.',
    ],
    'First login': [
      'Open the Terms of Service, Privacy Policy and Community, Safety & Moderation. Each section is marked as you open it.',
      'After opening all three, check the acknowledgment and tap OK. AI can make mistakes. Please report inappropriate content.',
    ],
  },
} as const;

export const marketplacePreviewRelease = {
  build: 4228,
  date: '26 December 2026',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
