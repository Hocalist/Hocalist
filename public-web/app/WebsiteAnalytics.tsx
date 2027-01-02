'use client';

import Script from 'next/script';
import { usePathname } from 'next/navigation';
import { useEffect, useState } from 'react';

const measurementId = 'G-Q8XK3M608D';
const publicPages = new Set([
  '/', '/download', '/how-it-works', '/pricing', '/blog', '/support',
  '/safety', '/privacy', '/terms', '/legal', '/refund-cancellation'
]);

type AnalyticsWindow = Window & {
  dataLayer?: unknown[];
  'ga-disable-G-Q8XK3M608D'?: boolean;
};

function gtag(..._args: unknown[]) {
  const browser = window as AnalyticsWindow;
  (browser.dataLayer ??= []).push(arguments);
}

let configured = false;

export default function WebsiteAnalytics() {
  const path = usePathname();
  const [enabled, setEnabled] = useState(false);

  useEffect(() => {
    if (!['hocalist.com', 'www.hocalist.com'].includes(location.hostname)) return;
    const browser = window as AnalyticsWindow;
    const allowed = publicPages.has(path) || (path.startsWith('/blog/') && path !== '/blog/preview');
    browser['ga-disable-G-Q8XK3M608D'] = !allowed;
    setEnabled(allowed);
    if (!allowed) return;

    if (!configured) {
      gtag('js', new Date());
      gtag('config', measurementId, {
        allow_google_signals: false,
        allow_ad_personalization_signals: false,
        page_location: location.origin + path
      });
      configured = true;
    }

    function recordDownload(event: MouseEvent) {
      const link = event.target instanceof Element ? event.target.closest('a[href]') : null;
      if (!(link instanceof HTMLAnchorElement)) return;
      const destination = new URL(link.href);
      if (destination.origin === location.origin && destination.pathname === '/download/android') {
        gtag('event', 'app_download_click', { platform: 'android' });
      }
    }
    document.addEventListener('click', recordDownload, true);
    return () => document.removeEventListener('click', recordDownload, true);
  }, [path]);

  return enabled ? <Script src={`https://www.googletagmanager.com/gtag/js?id=${measurementId}`} strategy="afterInteractive" /> : null;
}
