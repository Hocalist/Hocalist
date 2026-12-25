// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/android-4210/Hocalist-Android-4210.apk',
  bytes: 121137899,
  sha256: '163d9e2453e091abff52423e85c679dd95ccc6f32e2e60bfbe6c3002dc9df032',
} as const;

export const marketplacePreviewRelease = {
  build: 4210,
  date: '25 December 2026',
  version: '1.0.0',
  notes: [
    'See HocaCredits fees, monthly leads and discounts for each seller plan.',
    'Pay a Pro or Elite invoice through the seller’s provider before sharing your PIN.',
    'Save confirmed buyers in Meets with Pro or Elite, or view customer insights with Elite.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
