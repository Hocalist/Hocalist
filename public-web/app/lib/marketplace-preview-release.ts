// Both website download routes and the Android updater use this signed APK.
const releaseAsset = {
  assetUrl: 'https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-4195/Hocalist-Android-Preview-4195.apk',
  bytes: 120480563,
  sha256: '9db2c26acd2dc28330a2f3024316e94cce8f8d9be4ec4d029693925017f14e1e',
} as const;

export const marketplacePreviewRelease = {
  build: 4195,
  date: '24 December 2026',
  version: '1.0.0',
  sourceCommit: '4135eb467a8193e919338ec3b17346c49457f428',
  notes: [
    'Compare Free, Pro and Elite benefits in Plans & credits.',
    'Choose a plan directly on its card.',
    'Review the price and confirm before changing a subscription.',
  ],
  arm64: releaseAsset,
  arm32: releaseAsset,
} as const;
