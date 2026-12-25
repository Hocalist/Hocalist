import { AdminStateNotice } from "../../admin-state";
import { AdminShell, PageHeader } from "../../components";
import { decodeCommercialConfig } from "../../lib/admin-commercial";
import { loadCommercialConfig } from "../../lib/admin-data";

import { CommercialConfigPanel } from "./commercial-config";
import { PricingPanel } from "./pricing-panel";
import { decodePricing } from "../../lib/admin-pricing";

export const dynamic = "force-dynamic";

export default async function CommercialConfig() {
  const load = await loadCommercialConfig();
  const pricing = load.state === "ok" ? decodePricing(load.data) : null;
  const decoded = load.state === "ok" && !pricing ? decodeCommercialConfig(load.data) : null;
  return (
    <AdminShell>
      <PageHeader
        title={pricing ? "Seller fees and buyer rewards" : "Deposit & reward configuration"}
        description={pricing
          ? "Changes apply to new offers only. Existing offers keep their fees, discounts and rewards."
          : "Admin-managed deposit options and buyer reward policy. Every edit passes the reviewed commercial command with a carried revision; historical batches keep their frozen rates."}
      />
      <AdminStateNotice
        load={load.state === "ok" && !decoded && !pricing ? { state: "error", message: "The backend returned an invalid configuration." } : load}
      />
      {pricing && <PricingPanel initial={pricing} />}
      {decoded ? <CommercialConfigPanel initial={decoded} /> : null}
    </AdminShell>
  );
}
