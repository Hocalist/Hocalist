import { AdminShell, PageHeader } from "../components";
import { DeletionQueue } from "./deletion-queue";

export const dynamic = "force-dynamic";

export default function Page() {
  return <AdminShell>
    <PageHeader title="Account deletion requests"
      description="Review verified deletion requests and check for pending payouts, remaining balances, and other holds." />
    <DeletionQueue />
  </AdminShell>;
}
