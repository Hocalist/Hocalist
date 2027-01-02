import type { Metadata } from 'next';
import LocalBuyers from './LocalBuyers';
import './local-buyers.css';

export const metadata: Metadata = {
  title: 'Find Local Buyers',
  description: 'Browse sample requests for products and services and join Hocalist as a seller.',
  alternates: { canonical: '/local-buyers' },
  robots: { index: false, follow: true },
};

export default function LocalBuyersPage() {
  return <LocalBuyers />;
}
