// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4056/Hocalist-Android-Preview-4056.apk',
  bytes: 119210757,
  sha256: '0fb8c803a73d1cbde6738c50206c344e53ec7e205aeb2650bc87da4bd309702c',
} as const;

export const marketplacePreviewRelease = {
  build: 4056,
  date: '1 December 2026',
  version: '1.0.0',
  sourceCommit: '25cddb15a078c210da2a510487f314917f048e1e',
  notes: ["Buyers and sellers can select Other party didn't show up when canceling a meetup."],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
