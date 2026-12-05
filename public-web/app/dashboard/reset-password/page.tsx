import Link from 'next/link';
import { PageShell } from '../../site-content';
import ResetPassword from './ResetPassword';
import '../dashboard.css';

export const metadata = { title: 'Reset your Hocalist password', robots: { index: false, follow: false } };

export default function ResetPasswordPage() {
  return <PageShell><main className="dashboard-shell dashboard-welcome">
    <section className="dashboard-card dashboard-sign-in">
      <h1>Set a new password</h1>
      <ResetPassword />
      <Link href="/dashboard">Back to sign in</Link>
    </section>
  </main></PageShell>;
}
