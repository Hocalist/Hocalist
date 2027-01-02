import { samples } from '../../local-buyers/types';

// Keep the previous URL safe for visitors with an older page open.
export function GET() {
  return Response.json(samples, {
    headers: { 'Cache-Control': 'no-store', 'X-Robots-Tag': 'noindex' },
  });
}
