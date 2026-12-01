import { AdminShell, PageHeader } from "../components";
import Link from "next/link";
import { RecordsPanel } from "../records-panel";
import { RECORDS } from "../lib/admin-records";
export const dynamic = "force-dynamic";
export default function Page() {
 const definition=RECORDS.users;
 return <AdminShell><PageHeader title={definition.title} description={definition.description}/><p><Link href="/account-deletions">Account deletion requests →</Link></p><RecordsPanel resource="users"/></AdminShell>;
}
