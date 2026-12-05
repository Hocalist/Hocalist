import type { Metadata } from 'next';
import { PageShell } from '../site-content';
import Dashboard from './Dashboard';
import './dashboard.css';

export const metadata: Metadata = {
  title: 'My Hocalist',
  robots: { index: false, follow: false },
};

export default function DashboardPage() {
  return <PageShell><Dashboard /></PageShell>;
}
