// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4076/Hocalist-Android-Preview-4076.apk',
  bytes: 119398403,
  sha256: '4293c02966c5cddfc52f30683f3455bb015f6c7bed069ac14b2bff5c6f42ba58',
} as const;

export const marketplacePreviewRelease = {
  build: 4076,
  date: '4 December 2026',
  version: '1.0.0',
  sourceCommit: '0bcc7a6b32e05958569826d726b6a5ca1e70ced9',
  notes: [
    'Buyer Home shows a deal in progress after you reply to the seller about that offer.',
    'Trusted contacts moved to More, under Support & Safety.',
    'Locations & addresses moved to Edit profile.',
    'Legal & Privacy has its own section in More.',
    'Notification preferences moved to Account Settings, under Preferences.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
