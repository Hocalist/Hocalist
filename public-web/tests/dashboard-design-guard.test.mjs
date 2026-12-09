import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';

const webRoot = new URL('../', import.meta.url);
const manifest = JSON.parse(readFileSync(new URL('dashboard-design-baseline.json', import.meta.url), 'utf8'));

test('desktop dashboard presentation changes are reviewed against the private baseline', () => {
  const dashboard = new URL('app/dashboard/', webRoot);
  const paths = [
    'app/globals.css',
    'public/brand/hocalist-concept-wordmark.png',
    ...readdirSync(dashboard, { recursive: true })
      .map(path => path.replaceAll('\\', '/'))
      .filter(path => /\.(tsx|css)$/.test(path))
      .map(path => `app/dashboard/${path}`),
  ];
  const current = new Set(paths);
  const differences = Object.keys(manifest)
    .filter(path => !current.has(path))
    .map(path => `Removed: ${path}`);

  for (const path of paths.sort()) {
    const file = readFileSync(new URL(path, webRoot));
    const content = path.endsWith('.png') ? file : file.toString('utf8').replaceAll('\r\n', '\n');
    const fingerprint = createHash('sha256').update(content).digest('hex');
    if (manifest[path] !== fingerprint) {
      differences.push(`${manifest[path] ? 'Changed' : 'New'}: ${path} (${fingerprint})`);
    }
  }

  assert.equal(differences.length, 0, [
    ...differences,
    'Review the affected and neighboring screens. Update only approved fingerprints after visual verification.',
  ].join('\n'));
});
