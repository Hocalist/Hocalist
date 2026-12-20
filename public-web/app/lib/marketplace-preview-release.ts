// Pinned preview assets; the regular Android download remains independent.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4125/Hocalist-Android-Preview-4125.apk',
  bytes: 120463519,
  sha256: '705c9fecbb4abaaadffaf51a3d70ea8a7e111bbc05ff630f3c0146d8c67b2073',
} as const;

export const marketplacePreviewRelease = {
  build: 4125,
  date: '20 December 2026',
  version: '1.0.0',
  sourceCommit: 'e1badf3f949aecb80a0a117aefad65895db6da17',
  notes: [
    'Meetups with an expired purchase PIN leave Deals in progress for both buyers and sellers.',
    'Seller Meets groups past and canceled meetups under Closed, with outcome badges and a separate Completed tab.',
    'Chat reflects accepted or declined meetup changes without asking for the same decision again.',
    'Meeting details shows Change declined beside the price and keeps the confirmed time and location below.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
