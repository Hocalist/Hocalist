import { functionsBase, siteConfig } from '../lib/website-session';

const headers = {
  'Cache-Control': 'no-store',
  'Referrer-Policy': 'no-referrer',
  'X-Content-Type-Options': 'nosniff',
  'X-Robots-Tag': 'noindex, nofollow, noarchive',
  'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self'; img-src blob:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'",
};

export function GET() {
  return new Response(`<!doctype html><html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Shared meetup | Hocalist</title><link rel="stylesheet" href="/meetup-viewer.css">
<script defer src="/meetup-viewer.js"></script></head><body><main>
<h1>Shared meetup</h1>
<form id="access"><label for="code">Enter the access code from the person who shared this link.</label>
<input id="code" type="text" required maxlength="12" autocapitalize="off" autocomplete="off" spellcheck="false">
<button type="submit">View meetup</button></form>
<p id="status" role="status"></p>
<section id="details" hidden>
<p id="time"></p><p id="place"></p>
<img id="photo" width="64" height="64" alt="" hidden>
<p id="profile"></p><p id="vehicle"></p><p id="location"></p>
<a id="map" target="_blank" rel="noopener noreferrer" hidden>Open latest location in Google Maps</a>
</section></main></body></html>`, {headers: {...headers, 'Content-Type': 'text/html; charset=utf-8'}});
}

export async function POST(request: Request) {
  const rejected = (status: number) => new Response(null, {status, headers});
  const config = siteConfig();
  if (!config) return rejected(503);
  const length = Number(request.headers.get('Content-Length'));
  if (!Number.isInteger(length) || length < 1 || length > 512) return rejected(400);
  try {
    const {token, code, photo} = await request.json();
    if (typeof token !== 'string' || !/^[0-9a-f]{64}$/.test(token) ||
        typeof code !== 'string' || !/^[0-9a-f]{12}$/.test(code)) return rejected(404);
    const upstream = await fetch(functionsBase(config) + '/hocalist-meetup-share', {
      method: 'POST',
      headers: {'Content-Type': 'application/json', apikey: config.anonKey},
      body: JSON.stringify({token, code, photo: photo === true}),
      cache: 'no-store',
      signal: AbortSignal.timeout(10000),
    });
    if (!upstream.ok) {
      await upstream.body?.cancel();
      return rejected(upstream.status >= 500 ? 503 : 404);
    }
    return new Response(upstream.body, {
      headers: {...headers, 'Content-Type': photo === true ? 'image/jpeg' : 'application/json'},
    });
  } catch {
    return rejected(503);
  }
}
