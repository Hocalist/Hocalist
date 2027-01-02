const paths = {
  home: 'M3 10 12 3l9 7v10H3z M9 20v-7h6v7',
  offers: 'M20 13 13 20 3 10V3h7z M7 7h.01',
  chats: 'M21 11a7 7 0 0 1-7 7H8l-5 3 1-6a7 7 0 0 1 6-11h4a7 7 0 0 1 7 7z',
  rewards: 'M3 8h18v4H3z M5 12v8h14v-8 M12 8v12 M12 8C6 8 6 3 9 3c2 0 3 3 3 5 6 0 6-5 3-5-2 0-3 3-3 5z',
  trophy: 'M6 3h12v6a6 6 0 0 1-12 0z M6 5H2v2a5 5 0 0 0 5 5 M18 5h4v2a5 5 0 0 1-5 5 M12 15v4 M7 21h10l-2-2H9z M12 6l1 2 2 .3-1.5 1.5.4 2.2-1.9-1-1.9 1 .4-2.2L9 8.3l2-.3z',
  shield: 'M12 2c3 2 6 3 9 3v6c0 5-4 9-9 11-5-2-9-6-9-11V5c3 0 6-1 9-3z M7 12l3 3 7-7',
  info: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0z M12 11v5 M12 7.5h.01',
  bell: 'M18 8a6 6 0 0 0-12 0c0 7-2 7-2 9h16c0-2-2-2-2-9 M10 21h4',
  plus: 'M12 5v14 M5 12h14',
  place: 'M19 10c0 5-7 11-7 11S5 15 5 10a7 7 0 1 1 14 0z M12 10h.01',
  clock: 'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20z M12 6v6l4 2',
  lock: 'M5 10h14v11H5z M8 10V7a4 4 0 0 1 8 0v3 M12 14v3',
  star: 'm12 3 2.8 5.7 6.2.9-4.5 4.4 1.1 6.2-5.6-3-5.6 3 1.1-6.2L3 9.6l6.2-.9z',
  meeting: 'M4 5h16v16H4z M4 10h16 M8 3v4 M16 3v4 M8 15l2 2 5-5',
  key: 'M14 3a5 5 0 1 1-3 9l-7 7H2v-4l8-7a5 5 0 0 1 4-5z M16 7h.01',
  manage: 'M4 6h16 M4 12h16 M4 18h16 M9 3v6 M15 9v6 M9 15v6',
  profile: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M4 21v-2a5 5 0 0 1 5-5h6a5 5 0 0 1 5 5v2',
  product: 'M5 5h14v16H5z M8 5V3h8v2 M8 10h8 M8 14h8 M8 18h5',
  arrow: 'm9 5 7 7-7 7',
  search: 'M10 17a7 7 0 1 0 0-14 7 7 0 0 0 0 14z M15 15l6 6',
  image: 'M4 4h16v16H4z M4 16l5-5 4 4 3-3 4 4 M9 8h.01',
  sparkle: 'M12 3l2.6 6.4L21 12l-6.4 2.6L12 21l-2.6-6.4L3 12l6.4-2.6z M20 3v4 M18 5h4',
};

export default function DashboardIcon({ name }: { name: keyof typeof paths }) {
  return <svg className="dashboard-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7"
    strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d={paths[name]} /></svg>;
}
