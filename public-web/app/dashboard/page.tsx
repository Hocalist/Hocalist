import type { Metadata } from 'next';
import { PageShell } from '../site-content';
import Dashboard from './Dashboard';
import './dashboard.css';

export const metadata: Metadata = {
  title: 'My Hocalist',
  robots: { index: false, follow: false },
};

export default async function DashboardPage({ searchParams }: {
  searchParams: Promise<{ section?: string | string[] }>;
}) {
  const { section } = await searchParams;
  return <PageShell><Dashboard openRewards={section === 'rewards'} /></PageShell>;
}
