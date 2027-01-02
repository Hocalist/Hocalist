import { NextResponse } from 'next/server';
import { guardMutation, guardFailure, readBoundedJson } from '../lib/website-guard';
import { record } from '../lib/marketplace-dashboard';
import { authCookie } from '../lib/dashboard-auth';
import { dashboardCache } from '../lib/dashboard-session';

export async function POST(request:Request) {
  const guard=guardMutation(request,{policy:'session',maxBytes:512});
  if(!guard.ok)return guardFailure(guard);
  const body=await readBoundedJson(request,512);
  const token=body.ok?record(body.body)?.token:null;
  if(typeof token!=='string'||!/^[a-f0-9]{64}$/.test(token))return new Response(null,{status:400,headers:dashboardCache});
  const response=NextResponse.json({ok:true},{headers:dashboardCache});
  response.cookies.set('hocalist_deletion_link',token,authCookie('/api/dashboard/deletion',1200));
  return response;
}

export function GET() {
  return new Response(`<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Confirm account deletion | Hocalist</title>
<style>body{font:1.1rem system-ui;color:#14162e;background:#f6f7fc;margin:0;padding:32px 20px}main{max-width:32rem;margin:8vh auto;background:white;border:1px solid #e2e3ee;border-radius:18px;padding:24px}p{line-height:1.5}a{display:inline-block;background:#2214ce;color:white;padding:12px 18px;border-radius:10px;text-decoration:none}</style>
<main><h1>Confirm account deletion</h1><p>Sign in again to review your request.</p>
<a id="browser" hidden href="/dashboard/confirm-deletion">Continue in browser</a>
<a id="open" hidden>Continue in Hocalist</a><p id="invalid" hidden>This link is incomplete. Request a new email in Hocalist.</p></main>
<script>const token=location.hash.slice(1);if(/^[a-f0-9]{64}$/.test(token)){
const open=document.getElementById('open');open.href='com.hocalist.app://confirm-deletion/#'+token;open.hidden=false;
const browser=document.getElementById('browser');browser.hidden=false;
browser.onclick=async event=>{event.preventDefault();try {
const r=await fetch('/confirm-account-deletion',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({token})});
if(!r.ok)throw Error();location.replace('/dashboard/confirm-deletion');
}catch{document.getElementById('invalid').hidden=false}};
}else{document.getElementById('invalid').hidden=false;}</script>`, {
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'Referrer-Policy': 'no-referrer',
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'",
    },
  });
}
