import { marketplacePreviewRelease as release } from '../../../lib/marketplace-preview-release';

export function GET() {
  return Response.json({
    build: release.build,
    bytes: release.arm64.bytes,
    sha256: release.arm64.sha256,
    notes: release.notes,
    sections: release.changes.sections,
  }, { headers: { 'Cache-Control': 'no-store' } });
}
