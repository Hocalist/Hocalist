import type { Metadata } from 'next';
import { PageShell } from '../site-content';
import Dashboard from './Dashboard';
import MobileDashboard from '../MobileDashboard';
import './dashboard.css';

export const metadata: Metadata = {
  title: 'My Hocalist',
  robots: { index: false, follow: false },
};

export default async function DashboardPage({ searchParams }: {
  searchParams: Promise<{ section?: string | string[]; role?: string | string[] }>;
}) {
  const { section, role } = await searchParams;
  const dashboard = <Dashboard openRewards={section === 'rewards'} preferSeller={role === 'seller'} />;
  return <PageShell><MobileDashboard>{dashboard}</MobileDashboard></PageShell>;
}
