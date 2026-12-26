import { createHash } from 'node:crypto';
import { marketplacePreviewRelease as release } from '../app/lib/marketplace-preview-release.ts';

const github = 'https://github.com/Hocalist/Hocalist/releases/download';
const trustedHosts = new Set([
  'github.com', 'release-assets.githubusercontent.com', 'objects.githubusercontent.com',
]);

async function verifyDownload(label, address, expected) {
  const signal = AbortSignal.timeout(120000);
  let url = new URL(address);
  for (let hop = 0; hop < 5; hop++) {
    if (url.protocol !== 'https:' || url.username || url.password || url.port ||
        !trustedHosts.has(url.hostname)) {
      throw new Error(label + ' redirected to an untrusted address');
    }
    const response = await fetch(url, { redirect: 'manual', signal });
    if (response.status !== 200) {
      await response.body?.cancel();
      const next = response.headers.get('location');
      if (!next || ![301, 302, 303, 307, 308].includes(response.status)) {
        throw new Error(label + ' returned HTTP ' + response.status);
      }
      url = new URL(next, url);
      continue;
    }
    const digest = createHash('sha256');
    let bytes = 0;
    for await (const chunk of response.body) {
      bytes += chunk.length;
      if (bytes > expected.bytes) throw new Error(label + ' exceeded the expected size');
      digest.update(chunk);
    }
    if (bytes !== expected.bytes || digest.digest('hex') !== expected.sha256) {
      throw new Error(label + ' does not match the signed APK');
    }
    console.log(label + ' verified (' + bytes + ' bytes)');
    return;
  }
  throw new Error(label + ' exceeded the Android redirect limit');
}

export function checkReleaseNotes({ build, changes, notes }) {
  if (changes?.build !== build || !changes.sections ||
      typeof changes.sections !== 'object' || Array.isArray(changes.sections)) {
    throw new Error('Provide grouped release notes for Android build ' + build);
  }
  const sections = Object.entries(changes.sections);
  const valid = (text, max) => typeof text === 'string' &&
    text.length > 0 && text.length <= max && text === text.trim();
  if (!sections.length || sections.some(([title, entries]) =>
    !valid(title, 60) || !Array.isArray(entries) || !entries.length ||
    entries.some(entry => !valid(entry, 240)))) {
    throw new Error('Each section needs a title and at least one valid change');
  }
  const all = sections.flatMap(([, entries]) => entries);
  if (!Array.isArray(notes) || notes.length !== all.length ||
      all.some((entry, index) => notes[index] !== entry)) {
    throw new Error('The update feed must include every change in order');
  }
}

export async function checkAndroidRelease(metadata) {
  checkReleaseNotes(metadata);
  const { build, arm64, arm32 } = metadata;
  if (!Number.isSafeInteger(build) || build < 1 ||
      !Number.isSafeInteger(arm64.bytes) || arm64.bytes < 1 || arm64.bytes > 250000000 ||
      !/^[a-f0-9]{64}$/.test(arm64.sha256) ||
      arm32.assetUrl !== arm64.assetUrl || arm32.bytes !== arm64.bytes ||
      arm32.sha256 !== arm64.sha256) {
    throw new Error('Invalid or inconsistent Android release metadata');
  }
  // Installed builds through 4210 construct this address independently of the website.
  const compatibilityUrl = github + '/marketplace-preview-' + build +
    '/Hocalist-Android-Preview-' + build + '.apk';
  await verifyDownload('In-app updater for build ' + build, compatibilityUrl, arm64);
  if (arm64.assetUrl !== compatibilityUrl) {
    await verifyDownload('Website download for build ' + build, arm64.assetUrl, arm64);
  }
}

if (process.env.VERCEL_ENV === 'production' || process.argv.includes('--verify')) {
  await checkAndroidRelease(release);
}
