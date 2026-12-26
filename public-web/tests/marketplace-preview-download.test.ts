import { test } from 'node:test';
import { strict as assert } from 'node:assert';
import { GET } from '../app/download/android-preview/route';
import { GET as latest } from '../app/download/android-preview/latest/route';
import { GET as regularDownload } from '../app/download/android/route';
import { marketplacePreviewRelease as preview } from '../app/lib/marketplace-preview-release';

test('preview defaults to the pinned ARM64 APK and supports older ARM phones', () => {
  for (const [query, expected] of [
    ['', preview.arm64.assetUrl],
    ['?architecture=arm32', preview.arm32.assetUrl],
    ['?architecture=https://unrelated.test/file.apk', preview.arm64.assetUrl],
  ]) {
    const response = GET(new Request(`https://www.hocalist.com/download/android-preview${query}`));
    assert.equal(response.status, 307);
    assert.equal(response.headers.get('Location'), expected);
    assert.equal(response.headers.get('Cache-Control'), 'no-store');
  }
});

test('both Android download routes point to the same complete, signed release', () => {
  for (const asset of [preview.arm64, preview.arm32]) {
    assert.ok(asset.bytes > 1000000);
    assert.match(asset.sha256, /^[a-f0-9]{64}$/);
    assert.equal(new URL(asset.assetUrl).hostname, 'github.com');
    assert.equal(asset.assetUrl, preview.arm64.assetUrl);
  }
  assert.equal(regularDownload().headers.get('Location'), preview.arm64.assetUrl);
});

test('the update check advertises the same signed APK as both website download routes', async () => {
  assert.equal(preview.changes.build, preview.build);
  const response = latest();
  assert.equal(response.headers.get('Cache-Control'), 'no-store');
  assert.deepEqual(await response.json(), {
    build: preview.build,
    bytes: preview.arm64.bytes,
    sha256: preview.arm64.sha256,
    notes: Object.values(preview.changes.sections).flat(),
    sections: preview.changes.sections,
  });
  for (const asset of [preview.arm64, preview.arm32]) {
    assert.equal(asset.bytes, preview.arm64.bytes);
    assert.equal(asset.sha256, preview.arm64.sha256);
    assert.ok(asset.assetUrl.endsWith(`/android-${preview.build}/Hocalist-Android-${preview.build}.apk`));
  }
});
