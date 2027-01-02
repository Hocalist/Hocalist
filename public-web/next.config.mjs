/** @type {import('next').NextConfig} */
const nextConfig = {
  poweredByHeader: false,
  async rewrites() {
    const base = '/dashboard/mobile';
    const paths = ['avatar', 'photos', 'chat-photo', 'offer-photo', 'calls', 'commerce', 'store',
      'deals', 'rewards', 'rewards/withdrawals', 'requests', 'offers', 'notifications', 'saved-sellers',
      'purchase-review', 'meetup-safety', 'seller-home', 'shopping', 'account', 'verification', 'browser-push'];
    return [
      ...paths.map(path => ({ source: base + '/api/' + path, destination: '/api/dashboard/' + path })),
      { source: base + '/logout', destination: '/api/session/logout' },
    ];
  },
  async redirects() {
    // The app's signed-in billing handoff uses www. Keep checkout returns on
    // that same host so its private session and Return to app cookies survive.
    return [{source:'/billing/:path*',has:[{type:'host',value:'hocalist.com'}],
      destination:'https://www.hocalist.com/billing/:path*',permanent:false}];
  },
  async headers() {
    const rules = [{ source: '/:path*', headers: [
      { key: 'Content-Security-Policy', value: "default-src 'self'; base-uri 'self'; object-src 'none'; frame-ancestors 'none'; form-action 'self'; script-src 'self' 'unsafe-inline'" + (process.env.NODE_ENV === 'production' ? '' : " 'unsafe-eval'") + "; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data: blob: https://www.hocalist.com https://hocalist.com https://images.pexels.com; connect-src 'self'" },
      { key: 'X-Frame-Options', value: 'DENY' },
      { key: 'X-Content-Type-Options', value: 'nosniff' },
      { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
      { key: 'Permissions-Policy', value: 'camera=(), microphone=(), geolocation=()' },
    ] }, { source: '/blog/preview', headers: [
      { key: 'Cache-Control', value: 'private, no-store' },
      { key: 'X-Robots-Tag', value: 'noindex, nofollow' },
      { key: 'Referrer-Policy', value: 'no-referrer' },
    ] }];
    // Scope Stripe.js to billing pages. The API independently enforces the payment mode.
    const base = rules[0].headers[0].value;
    const analyticsPolicy = base
      .replace("script-src 'self'", "script-src 'self' https://www.googletagmanager.com")
      .replace("img-src 'self'", "img-src 'self' https://www.googletagmanager.com https://*.google-analytics.com")
      .replace("connect-src 'self'", "connect-src 'self' https://www.googletagmanager.com https://*.google-analytics.com https://*.analytics.google.com");
    for (const source of ['/', '/download', '/how-it-works', '/pricing', '/blog/:path*', '/support', '/safety', '/privacy', '/terms', '/legal', '/refund-cancellation']) {
      rules.push({ source, headers: [{ key: 'Content-Security-Policy', value: analyticsPolicy }] });
    }
    rules.push({ source: '/blog/preview', headers: [{ key: 'Content-Security-Policy', value: base }] });
    rules.push({ source: '/billing/:path*', headers: [{ key: 'Content-Security-Policy', value: base
      .replace("script-src 'self'", "script-src 'self' https://js.stripe.com https://*.js.stripe.com")
      .replace("connect-src 'self'", "connect-src 'self' https://api.stripe.com https://m.stripe.com https://m.stripe.network")
      + '; frame-src https://js.stripe.com https://*.js.stripe.com https://hooks.stripe.com; worker-src blob:' }] });
    rules.push({ source: '/dashboard', headers: [
      { key: 'Permissions-Policy', value: 'camera=(self), microphone=(self), geolocation=(self)' },
    ] });
    rules.push({ source: '/dashboard/mobile/:path*', headers: [
        { key: 'Permissions-Policy', value: 'camera=(self), microphone=(self), geolocation=(self)' },
        { key: 'Content-Security-Policy', value: base.replace("script-src 'self'", "script-src 'self' 'wasm-unsafe-eval'") + "; worker-src 'self' blob:" },
        { key: 'X-Robots-Tag', value: 'noindex, nofollow' },
    ] });
    return rules;
  },
};
export default nextConfig;
