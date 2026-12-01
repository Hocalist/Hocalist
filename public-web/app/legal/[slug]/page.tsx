import { LegalDocument } from '../legal-document';
import policies from '../policies.json';

type RouteProps = { params: Promise<{ slug: string }> };

export const dynamicParams = false;

export function generateStaticParams() {
  return policies
    .filter(({ path }) => path.startsWith('/legal/'))
    .map(({ slug }) => ({ slug }));
}

export async function generateMetadata({ params }: RouteProps) {
  const { slug } = await params;
  const policy = policies.find((item) => item.slug === slug);
  return policy ? { title: `${policy.title} | Hocalist`, description: policy.lead } : {};
}

export default async function LegalSubjectPage({ params }: RouteProps) {
  const { slug } = await params;
  return <LegalDocument slug={slug} />;
}
