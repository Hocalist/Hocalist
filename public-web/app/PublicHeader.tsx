'use client';
import { useRef, useState } from 'react';
import { siteNav } from './site-navigation';

type HeaderProps = {
  view?: 'home' | 'buyer' | 'seller' | 'buyers' | 'site';
  loginHref?: string;
};

export function PublicHeader({ view = 'site', loginHref = '/dashboard' }: HeaderProps) {
  const menu = useRef<HTMLDialogElement>(null);
  const [open, setOpen] = useState(false);
  const menuId = view + '-mobile-navigation';
  const links = siteNav.map(({ href, label }) => <a key={href} href={href}>{label}</a>);

  return (
    <div className={`market-header market-header-${view}${view === 'site' ? ' site-header' : ''}`}>
      <a className="market-brand" href="/" aria-label="Hocalist home">
        <img src="/mobile-home/hero.webp" alt="Hocalist Reverse Marketplace" />
      </a>
      <button type="button" className="market-toggle" aria-label="Menu"
        aria-haspopup="dialog" aria-controls={menuId} aria-expanded={open}
        onClick={() => {
          menu.current?.showModal();
          setOpen(true);
        }} />
      <a className="market-login" href={loginHref}>Log in</a>
      <nav className="market-desktop" aria-label="Primary navigation">
        {links}
        <a href="/about">About us</a>
        <a href="/support">Contact us</a>
      </nav>
      <dialog ref={menu} id={menuId} className="market-menu" aria-labelledby={menuId + '-title'}
        onClose={() => setOpen(false)}
        onClick={event => {
          if (event.target === event.currentTarget) menu.current?.close();
        }}>
        <div className="market-panel">
          <div className="market-title">
            <h2 id={menuId + '-title'}>Hocalist</h2>
            <button type="button" aria-label="Close menu" onClick={() => menu.current?.close()}>×</button>
          </div>
          <nav aria-label="Primary navigation" onClickCapture={event => {
            if (event.target instanceof HTMLAnchorElement) menu.current?.close();
          }}>
            <a href={loginHref}>Log in / Sign up</a>
            {links}
            <a href="/about">About us</a>
            <a href="/support">Contact us</a>
          </nav>
        </div>
      </dialog>
    </div>
  );
}
