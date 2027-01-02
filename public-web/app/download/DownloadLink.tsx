'use client';
import type { ReactNode, Ref } from 'react';

type DownloadLinkProps = {
  href: string;
  platform: 'android' | 'ios';
  children: ReactNode;
  variant?: 'primary' | 'secondary';
  className?: string;
  linkRef?: Ref<HTMLAnchorElement>;
  onStart?: () => void;
};

export function DownloadLink({ href, platform, children, variant = 'primary', className, linkRef, onStart }: DownloadLinkProps) {
  function record() {
    onStart?.();
    // Count a click, never claim it proves a completed install. No cross-site ID.
    void fetch('/api/waitlist', { method: 'POST', keepalive: true,
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ event: 'download_click', platform, source: 'download-page', eventId: crypto.randomUUID() }),
    }).catch(() => {});
  }
  return <a ref={linkRef} className={className ?? `button ${variant} small`} href={href} onClick={record}>{children}</a>;
}
