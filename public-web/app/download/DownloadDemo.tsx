'use client';

import { useRef, useState, type CSSProperties, type PointerEvent } from 'react';
import { DownloadLink } from './DownloadLink';
import { InstallationHelp } from './InstallationHelp';
import './download-demo.css';

type DownloadDemoProps = {
  android: string | null;
  ios: string | null;
  apk: boolean;
};

const benefits = [
  <>REQUEST<br />WHAT YOU<br />NEED, <strong>AT THE PRICE<br />YOU WANT IT</strong></>,
  <>CONNECT<br />WITH YOUR <strong>COMMUNITY</strong></>,
  <>WE MAKE IT<br />EASY, SAFE<br />AND FUN <strong>TO MAKE<br />DEALS</strong></>
];

export function DownloadDemo({ android, ios, apk }: DownloadDemoProps) {
  const androidLink = useRef<HTMLAnchorElement>(null);
  const track = useRef<HTMLDivElement>(null);
  const drag = useRef<{ id: number; start: number; limit: number } | null>(null);
  const [distance, setDistance] = useState(0);
  const [pulsing, setPulsing] = useState(false);
  const [requested, setRequested] = useState(false);

  function startDrag(event: PointerEvent<HTMLButtonElement>) {
    if (!event.isPrimary || event.button !== 0 || drag.current || !track.current) return;
    const limit = track.current.offsetHeight - event.currentTarget.offsetHeight;
    if (limit <= 0) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    drag.current = { id: event.pointerId, start: event.clientY, limit };
    setPulsing(false);
    setRequested(false);
  }

  function moveDrag(event: PointerEvent<HTMLButtonElement>) {
    const active = drag.current;
    if (!active || active.id !== event.pointerId) return;
    const offset = Math.min(active.limit, Math.max(0, event.clientY - active.start));
    setDistance(offset);
    if (offset >= active.limit - 3) setPulsing(true);
  }

  function resetDrag(event: PointerEvent<HTMLButtonElement>) {
    if (drag.current?.id !== event.pointerId) return;
    drag.current = null;
    setDistance(0);
  }

  function finishDrag(event: PointerEvent<HTMLButtonElement>) {
    const active = drag.current;
    if (!active || active.id !== event.pointerId) return;
    resetDrag(event);
    if (event.clientY - active.start >= active.limit - 3) {
      setPulsing(true);
      androidLink.current?.click();
    }
  }

  const progress = drag.current ? distance / drag.current.limit : 0;
  const step = progress < .2 ? -1 : progress < .47 ? 0 : progress < .74 ? 1 : 2;
  const motion = {
    '--drag-y': distance + 'px',
    '--lift': Math.min(1, progress / .2)
  } as CSSProperties;

  return (
    <section id="get-app" className="app-download" aria-labelledby="download-heading">
      <div className="download-intro">
        <h1 id="download-heading">Local deals, <em>in your pocket.</em></h1>
        <p>Set your budget and <strong>compare local offers.</strong> Selling? Find <strong>nearby buyers</strong> looking for what you offer.</p>
      </div>
      <div className="download-demo" style={motion}>
        <div className="download-scene">
          <div className="download-art">
            <img src="/mobile-home/download-art.png" width="862" height="1824"
              alt="A city bike request with a $150–$350 budget and a new $280 offer" />
          </div>
          <div className="download-benefits" aria-hidden="true">
            {benefits.map((text, index) => <p key={index} className={step === index ? 'current' : ''}>{text}</p>)}
          </div>
        </div>
        {android && <div className="drag-area">
          <span className="drag-label" id="drag-label">Drag down<br />to download</span>
          <div ref={track} className={pulsing ? 'drag-track pulsing' : 'drag-track'}>
            <span className="drag-target" aria-hidden="true"><span className="download-icon" /></span>
            <button type="button" className={drag.current ? 'drag-handle dragging' : 'drag-handle'}
              aria-label="Download for Android" aria-describedby="drag-label"
              onPointerDown={startDrag} onPointerMove={moveDrag} onPointerUp={finishDrag}
              onPointerCancel={resetDrag} onLostPointerCapture={resetDrag}
              onClick={event => { if (event.detail === 0) androidLink.current?.click(); }} />
          </div>
        </div>}
      </div>
      <div className="download-actions">
        {android ? <>
          <DownloadLink href={android} platform="android" linkRef={androidLink} className="android-download"
            onStart={() => { if (apk) setRequested(true); }}>
            <span className="download-icon" aria-hidden="true" />Download for Android
          </DownloadLink>
          {apk && <p className="version">Android 7 or later</p>}
          <p role="status">{requested && 'Download requested. Check your browser’s downloads.'}</p>
          {apk && <InstallationHelp />}
        </> : <p>Android coming soon <a href="#launch-updates">Notify me</a></p>}
        <p className="ios">
          {ios ? <DownloadLink href={ios} platform="ios" className="ios-download">
            {ios.includes('testflight.apple.com') ? 'Join iOS testing' : 'Download on the App Store'}
          </DownloadLink> : <>iOS coming soon <a href="#launch-updates">Notify me</a></>}
        </p>
      </div>
    </section>
  );
}
