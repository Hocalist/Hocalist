'use client';

import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import type { DashboardRole } from '../lib/marketplace-dashboard';

type Mode = 'voice' | 'video';
type Call = { id: string; conversation_id: string; mode: Mode; state: string };
type Signal = { seq: number; kind: string; payload: RTCIceCandidateInit & { generation: number; sdp?: string } };
type Frame = { call: Call | null; enabled?: boolean; signals?: Signal[]; status?: string };
const Calls = createContext<((conversation: string, mode: Mode) => void) | null>(null);

async function request<T>(role: DashboardRole, action: string, data: Record<string, unknown> = {}, keepalive = false): Promise<T> {
  const response = await fetch('/api/dashboard/calls', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, cache: 'no-store', keepalive,
    body: JSON.stringify({ role, action, ...data }), signal: AbortSignal.timeout(10000),
  });
  if (response.status === 429) throw Error('You reached the hourly call limit. Try again later.');
  if (!response.ok) throw Error('Call unavailable');
  return (await response.json()).data;
}

export function CallButtons({ conversation }: { conversation: string }) {
  const start = useContext(Calls);
  return start && <div className="dashboard-row-actions">
    <button type="button" className="button secondary" onClick={() => start(conversation, 'voice')}>Voice call</button>
    <button type="button" className="button secondary" onClick={() => start(conversation, 'video')}>Video call</button>
  </div>;
}

export function CallService({ role, children }: { role: DashboardRole; children: ReactNode }) {
  const [current, setCurrent] = useState<{ call: Call; outgoing: boolean }>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [enabled, setEnabled] = useState(false);
  const active = useRef(true);
  useEffect(() => {
    active.current = true;
    return () => { active.current = false; };
  }, []);
  useEffect(() => {
    if ((current && !['ended','declined','cancelled','expired'].includes(current.call.state)) || busy) return;
    let cancelled = false;
    let timer: number;
    async function check() {
      try {
        const result = await request<Frame>(role, 'incoming');
        if (cancelled) return;
        setEnabled(result.enabled !== false);
        if (result.call?.state === 'ringing') setCurrent({ call: result.call, outgoing: false });
      } catch { if (!cancelled) setEnabled(false); }
      if (!cancelled) timer = window.setTimeout(check, 2500);
    }
    void check();
    return () => { cancelled = true; window.clearTimeout(timer); };
  }, [role, current, busy]);
  async function start(conversation: string, mode: Mode) {
    if (current || busy) return;
    setError('');
    setBusy(true);
    try {
      const result = await request<Frame>(role, 'invite', { conversation, mode, key: crypto.randomUUID() });
      if (!result.call) throw Error('Busy');
      if (active.current) setCurrent({ call: result.call, outgoing: true });
      else await request(role, 'end', { id: result.call.id }, true);
    } catch (problem) {
      if (active.current) setError(problem instanceof Error && problem.message.includes('hourly call limit')
        ? problem.message : 'Could not start the call. Check the meetup or try again later.');
    }
    finally { if (active.current) setBusy(false); }
  }
  return <Calls.Provider value={enabled && !busy && !current ? start : null}>
    {error && <p role="alert">{error}</p>}
    {children}
    {current && <CallWindow key={current.call.id} role={role} {...current}
      onEnded={() => setCurrent(value => value ? { ...value, call: { ...value.call, state: 'ended' } } : undefined)}
      onClose={() => setCurrent(undefined)} />}
  </Calls.Provider>;
}

function CallWindow({ role, call, outgoing, onClose, onEnded }: {
  role: DashboardRole; call: Call; outgoing: boolean; onClose: () => void; onEnded: () => void;
}) {
  const [status, setStatus] = useState(outgoing ? 'Calling…' : 'Incoming call');
  const [answer, setAnswer] = useState<boolean | null>(outgoing ? call.mode === 'video' : null);
  const [muted, setMuted] = useState(false);
  const [camera, setCamera] = useState(false);
  const [seconds, setSeconds] = useState(0);
  const [remoteVideo, setRemoteVideo] = useState(false);
  const [silent, setSilent] = useState(false);
  const [ended, setEnded] = useState(false);
  const dialog = useRef<HTMLDialogElement>(null);
  const remote = useRef<HTMLVideoElement>(null);
  const local = useRef<HTMLVideoElement>(null);
  const media = useRef<MediaStream | null>(null);
  const finished = useRef(false);
  const stop = useRef<() => void>(() => {});
  const id = call.id;
  useEffect(() => {
    if (silent || ended || !['Calling…', 'Incoming call'].includes(status) || !window.AudioContext) return;
    const audio = new AudioContext();
    const oscillator = audio.createOscillator();
    const volume = audio.createGain();
    volume.gain.value = 0;
    oscillator.connect(volume).connect(audio.destination);
    oscillator.start();
    const ring = () => {
      const time = audio.currentTime;
      oscillator.frequency.setValueAtTime(440, time);
      volume.gain.setTargetAtTime(0.04, time, 0.03);
      volume.gain.setTargetAtTime(0, time + 0.55, 0.05);
    };
    ring();
    const timer = window.setInterval(ring, 2400);
    return () => { window.clearInterval(timer); oscillator.stop(); void audio.close(); };
  }, [silent, ended, status]);
  useEffect(() => {
    const element = dialog.current;
    element?.showModal();
    const leave = () => {
      if (!finished.current) void request(role, 'end', { id }, true).catch(() => {});
    };
    window.addEventListener('pagehide', leave);
    return () => {
      window.removeEventListener('pagehide', leave);
      stop.current();
      // A development remount reuses the same dialog. Only hang up on actual removal.
      queueMicrotask(() => { if (!element?.isConnected) leave(); });
    };
  }, [role, id]);
  useEffect(() => {
    if (answer !== null || ended) return;
    const timer = window.setInterval(async () => {
      try {
        const state = await request<Frame>(role, 'status', { id });
        if (state.call?.state !== 'ringing' && state.call?.state !== 'accepted') finish('Call ended');
      } catch { finish('Call unavailable'); }
    }, 2000);
    return () => window.clearInterval(timer);
  }, [answer, ended, id, role]);
  function finish(message: string, action?: 'end' | 'decline') {
    if (finished.current) return;
    finished.current = true;
    stop.current();
    setEnded(true);
    onEnded();
    setStatus(message);
    if (action) void request(role, action, { id }, true).catch(() => {});
  }
  useEffect(() => {
    if (answer === null || ended) return;
    let stopped = false;
    let connection: RTCPeerConnection | undefined;
    let timer = 0;
    let clock = 0;
    let cursor = 0;
    let generation = 0;
    let ready = false;
    let candidates: RTCIceCandidateInit[] = [];
    let started = 0;
    let disconnected = 0;
    const clearVideo = () => {
      if (remote.current) remote.current.srcObject = null;
      setRemoteVideo(false);
    };
    const release = () => {
      stopped = true;
      window.clearTimeout(timer);
      window.clearInterval(clock);
      connection?.close();
      media.current?.getTracks().forEach(track => track.stop());
      media.current = null;
      if (local.current) local.current.srcObject = null;
      clearVideo();
    };
    stop.current = release;
    const send = (kind: string, payload: Record<string, unknown>) =>
      request(role, 'signal', { id, key: crypto.randomUUID(), kind, payload: { ...payload, generation } });
    async function connect() {
      connection?.close();
      clearVideo();
      ready = false;
      candidates = [];
      const config = await request<RTCConfiguration>(role, 'ice', { id });
      if (stopped) return;
      const peer = new RTCPeerConnection(config);
      connection = peer;
      const stream = media.current!;
      for (const track of stream.getTracks()) peer.addTrack(track, stream);
      if (outgoing && call.mode === 'video' && !stream.getVideoTracks().length) peer.addTransceiver('video', { direction: 'recvonly' });
      peer.onicecandidate = event => {
        if (event.candidate && peer === connection && !stopped)
          void send('candidate', event.candidate.toJSON() as Record<string, unknown>).catch(() => {});
      };
      peer.ontrack = event => {
        if (stopped || peer !== connection || !remote.current) return;
        const track = event.track;
        if (track.kind === 'video' && call.mode !== 'video') return;
        const stream = remote.current.srcObject as MediaStream | null ?? new MediaStream();
        stream.addTrack(track);
        remote.current.srcObject = stream;
        if (track.kind === 'video') {
          track.onunmute = () => { if (!stopped && peer === connection) setRemoteVideo(true); };
          track.onmute = track.onended = () => { if (!stopped && peer === connection) setRemoteVideo(false); };
          setRemoteVideo(!track.muted);
        }
      };
      peer.onconnectionstatechange = () => {
        if (stopped || peer !== connection) return;
        if (peer.connectionState === 'connected') {
          disconnected = 0;
          setStatus('In call');
          if (!started) {
            started = Date.now();
            clock = window.setInterval(() => setSeconds(Math.floor((Date.now() - started) / 1000)), 1000);
          }
        } else if (['disconnected','failed'].includes(peer.connectionState)) {
          setStatus('Connecting…');
          setRemoteVideo(false);
          disconnected ||= Date.now();
        }
      };
      if (outgoing) {
        await peer.setLocalDescription(await peer.createOffer());
        if (!stopped) await send('offer', { sdp: peer.localDescription?.sdp });
      }
    }
    async function poll() {
      try {
        const snapshot = await request<Frame>(role, 'status', { id, cursor });
        if (stopped) return;
        if (!snapshot.enabled || !snapshot.call || !['ringing','accepted'].includes(snapshot.call.state) ||
            snapshot.call.mode !== call.mode) return finish('Call ended');
        if (snapshot.call.state === 'accepted') {
          if (!connection) { setStatus('Connecting…'); await connect(); }
          if (disconnected && Date.now() - disconnected > 20000 && !outgoing) return finish('Connection lost', 'end');
          if (disconnected && Date.now() - disconnected > 3500 && outgoing) {
            if (generation >= 3) return finish('Connection lost', 'end');
            generation++;
            disconnected = 0;
            await connect();
          }
          const signals = snapshot.signals ?? [];
          for (const signal of signals) {
            if (stopped || !connection) return;
            const data = signal.payload;
            const version = data.generation ?? 0;
            if (version > generation && !outgoing && signal.kind === 'offer') {
              generation = version;
              await connect();
              candidates = signals.filter(item => item.seq > cursor && item.seq < signal.seq &&
                item.kind === 'candidate' && item.payload.generation === generation).map(item => item.payload);
            }
            if (version > generation) {
              if (!outgoing && signal.kind === 'candidate') continue;
              break;
            }
            cursor = signal.seq;
            if (version !== generation) continue;
            if (signal.kind === 'candidate') {
              if (ready) await connection.addIceCandidate(data);
              else candidates.push(data);
            } else if (signal.kind === (outgoing ? 'answer' : 'offer') && data.sdp) {
              await connection.setRemoteDescription({ type: signal.kind, sdp: data.sdp });
              ready = true;
              for (const candidate of candidates) await connection.addIceCandidate(candidate);
              candidates = [];
              if (!outgoing) {
                await connection.setLocalDescription(await connection.createAnswer());
                await send('answer', { sdp: connection.localDescription?.sdp });
              }
            }
          }
        }
        if (!stopped) timer = window.setTimeout(poll, 500);
      } catch { if (!stopped) finish('Connection lost', 'end'); }
    }
    async function start() {
      const withVideo = answer === true && call.mode === 'video';
      let stream: MediaStream;
      try {
        stream = await navigator.mediaDevices.getUserMedia({ audio: true, video: withVideo });
      } catch (problem) {
        if (stopped) return;
        const devices = withVideo ? 'microphone and camera' : 'microphone';
        const message = !navigator.mediaDevices ? 'Open Hocalist in a browser that supports calls.' :
          problem instanceof DOMException && problem.name === 'NotFoundError'
            ? 'No compatible ' + devices + ' found. Connect a device and try again.'
            : 'Allow ' + devices + ' access in your browser and device settings, then try again.';
        finish(message, 'end');
        return;
      }
      if (stopped) { stream.getTracks().forEach(track => track.stop()); return; }
      media.current = stream;
      setCamera(!!stream.getVideoTracks().length);
      if (local.current) local.current.srcObject = stream;
      try {
        if (!outgoing) await request(role, 'accept', { id, mode: call.mode });
        if (!stopped) void poll();
      } catch { if (!stopped) finish('The call is no longer available. Try again.', 'end'); }
    }
    void start();
    return release;
  }, [answer, ended, id, role, outgoing, call.mode]);
  return <dialog className="payment-dialog call-window" ref={dialog} onCancel={event => {
    event.preventDefault(); if (ended) onClose(); else finish('Call ended', 'end');
  }}>
    <h3>{call.mode === 'voice' ? 'Voice call' : 'Video call'}</h3>
    {!ended && (status === 'Calling…' || status === 'Incoming call') && <>
      <div className="call-pulse" aria-hidden="true">{call.mode === 'voice' ? '☎' : '▸'}</div>
      <button type="button" className="dashboard-close" onClick={() => setSilent(!silent)}>{silent ? 'Restore ring' : 'Silence ring'}</button>
    </>}
    <p role="status">{status}</p>
    {!ended && <>
      <video className={remoteVideo ? 'call-remote' : 'call-audio'} ref={remote} autoPlay playsInline />
      <video ref={local} autoPlay muted playsInline hidden={!camera} />
      {status === 'In call' && <p className="call-timer">{Math.floor(seconds / 60)}:{String(seconds % 60).padStart(2,'0')}</p>}
    </>}
    <div className="dashboard-row-actions">
      {ended ? <button className="button primary" onClick={onClose}>Close</button> : answer === null ? <>
        <button className="button primary" onClick={() => setAnswer(call.mode === 'video')}>{call.mode === 'video' ? 'Answer with video' : 'Answer'}</button>
        {call.mode === 'video' && <button className="button secondary" onClick={() => setAnswer(false)}>Answer without video</button>}
        <button className="button secondary" onClick={() => finish('Call declined', 'decline')}>Decline</button>
      </> : <>
        <button className="button secondary" onClick={() => {
          media.current?.getAudioTracks().forEach(track => { track.enabled = muted; });
          setMuted(!muted);
        }}>{muted ? 'Unmute' : 'Mute'}</button>
        {answer && <button className="button secondary" onClick={() => {
          media.current?.getVideoTracks().forEach(track => { track.enabled = !camera; });
          setCamera(!camera);
        }}>{camera ? 'Camera off' : 'Camera on'}</button>}
        <button className="button primary" onClick={() => finish('Call ended', 'end')}>End call</button>
      </>}
    </div>
  </dialog>;
}
