// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4256/Hocalist-Android-4256.apk',
  bytes: 121598283,
  sha256: '9424d4892adca83c136ad56995ea340c8beda8da2eedc61935a9f1fd53796cda',
} as const;

const changes = {
  build: 4256,
  sections: {
    'Seller fees and withdrawals': [
      'Review fees before withdrawing an offer. Pro gets 3 protected withdrawals each month and Elite gets 5. Free sellers cannot withdraw offers.',
      'For paid offers, withdraw within 24 hours of your first reply or confirmation to avoid fees. Protection ends when both sides confirm the meetup or checkout begins.',
      'An eligible withdrawal uses a benefit automatically, even before a reply. A complimentary lead already used stays used. Earlier offers keep their original terms.',
      'A wallet funded by several deposits can cover a fee without a false one-cent top-up prompt.',
    ],
    'Buyer rewards': [
      'New rewards stay pending for 30 days after PIN confirmation. Earlier rewards keep their release dates.',
      'A dispute about one seller holds that seller’s share. A dispute about the sale holds all rewards until resolved.',
      'Only available rewards count toward the $20 withdrawal minimum. See exact reward amounts in deal history.',
    ],
    'Keyboard and navigation': [
      'The bottom tabs return to the bottom of the screen after you dismiss the keyboard.',
      'When you type a seller pitch, the message and both actions stay accessible above the keyboard.',
    ],
  },
} as const;
export const marketplacePreviewRelease = {
  build: 4256,
  date: '29 December 2026',
  version: '1.0.0',
  changes,
  notes: Object.values(changes.sections).flat(),
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
