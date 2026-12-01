export function GET() {
  return new Response(`<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Confirm account deletion | Hocalist</title>
<style>body{font:1.1rem system-ui;color:#14162e;background:#f6f7fc;margin:0;padding:32px 20px}main{max-width:32rem;margin:8vh auto;background:white;border:1px solid #e2e3ee;border-radius:18px;padding:24px}p{line-height:1.5}a{display:inline-block;background:#2214ce;color:white;padding:12px 18px;border-radius:10px;text-decoration:none}</style>
<main><h1>Confirm account deletion</h1><p>Open Hocalist on your phone to sign in again and confirm your request.</p>
<a id="open" hidden>Continue in Hocalist</a><p id="invalid" hidden>This link is incomplete. Request a new email in Hocalist.</p></main>
<script>const token=location.hash.slice(1);if(/^[a-f0-9]{64}$/.test(token)){const open=document.getElementById('open');open.href='com.hocalist.app://confirm-deletion/#'+token;open.hidden=false;}else{document.getElementById('invalid').hidden=false;}</script>`, {
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",
    },
  });
}
