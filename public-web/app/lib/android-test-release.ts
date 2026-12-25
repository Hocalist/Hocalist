import { marketplacePreviewRelease } from './marketplace-preview-release';

// Keep the existing download option in sync with the public Android release.
export const androidTestRelease = {
  pageUrl: 'https://www.hocalist.com/download/android',
  ...marketplacePreviewRelease.arm64,
  date: marketplacePreviewRelease.date,
  version: marketplacePreviewRelease.version,
} as const;
