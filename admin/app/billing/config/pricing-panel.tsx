"use client";
import {useRef, useState} from "react";
import {adminRpc, creditAdminCommand} from "../../lib/admin-client";
import {AdminIntent} from "../../lib/admin-intent";
import {commercialErrorMessage} from "../../lib/admin-commercial";
import type {Pricing} from "../../lib/admin-pricing";
import {decodePricing} from "../../lib/admin-pricing";

const plans = ["free", "pro", "elite"] as const;
const usd = new Intl.NumberFormat("en-US", {style:"currency", currency:"USD"});
type Edit = {
  label: string;
  value: number;
  unit: "HC" | "%" | "USD";
  field: string;
  plan?: string;
  upper_minor?: number | null;
};

function band(rows: {upper_minor:number|null}[], index:number) {
  const start = (rows[index-1]?.upper_minor ?? 0) + 1;
  const end = rows[index].upper_minor;
  if (end === null) return `Above ${usd.format((start-1)/100)}`;
  if (!index) return `Up to ${usd.format(end/100)}`;
  return `${usd.format(start/100)} – ${usd.format(end/100)}`;
}

function display({value,unit}:Edit) {
  if (unit === "%") return `${value}%`;
  return unit === "HC" ? `${value.toFixed(3).replace(/0$/, "")} HC` : `$${value.toFixed(4).replace(/0{1,2}$/, "")}`;
}

export function PricingPanel({initial}:{initial:Pricing}) {
  const [rates,setRates] = useState(initial);
  const [editing,setEditing] = useState<Edit|null>(null);
  const [draft,setDraft] = useState("");
  const [busy,setBusy] = useState(false);
  const [message,setMessage] = useState("");
  const [retry,setRetry] = useState(false);
  const intent = useRef(new AdminIntent());

  function editButton(edit:Edit) {
    return <button type="button" className="row-action" disabled={busy || retry}
      aria-label={`Edit ${edit.label}, ${display(edit)}`}
      onClick={() => {setEditing(edit);setDraft(String(edit.value));setMessage("");}}>
      {display(edit)}
    </button>;
  }

  async function save() {
    if (!editing || busy) return;
    const amount = Number(draft);
    const scale = editing.unit === "HC" ? 200 : editing.unit === "USD" ? 100 : editing.plan ? 10 : 1;
    const value = Number((amount * scale).toFixed(4));
    if (!/^\d+(\.\d+)?$/.test(draft.trim()) || !Number.isFinite(amount) || amount<0 || amount>10000 ||
        (editing.unit !== "USD" && !Number.isInteger(value)) || amount!==value/scale) {
      setMessage("Check the amount and decimal places.");
      return;
    }
    const change = intent.current.prepare("pricing.set", {
      field:editing.field, plan:editing.plan, upper_minor:editing.upper_minor,
      value, expected_revision:rates.revision,
    });
    setBusy(true);
    setMessage("");
    const saved = await creditAdminCommand(change.operation,change.input,change.key);
    if (!saved.ok) {
      const error = saved.message.toLowerCase();
      const rejected = /invalid_pricing|reward_exceeds_fee|revision_conflict|idempotency_conflict/.test(error);
      if (rejected) intent.current.acknowledged();
      setRetry(!rejected);
      setMessage(error.includes("reward_exceeds_fee") ? "The reward must leave a positive fee after discounts."
        : error.includes("invalid_pricing") ? "Check plan order, discount tiers and reward limits."
        : commercialErrorMessage(saved));
      setBusy(false);
      return;
    }
    intent.current.acknowledged();
    setEditing(null);
    setRetry(false);
    const loaded = await adminRpc("admin_commercial_config",{});
    const latest = loaded.ok ? decodePricing(loaded.data) : null;
    if (latest) setRates(latest);
    setMessage(latest ? "Saved for new offers." : "Saved. Refresh to see the new rates.");
    setBusy(false);
  }

  return <section className="section">
    {message && <p role="status">{message}</p>}
    {editing && <form className="form-grid" onSubmit={event=>{event.preventDefault();void save();}}>
      <label>{editing.label} ({editing.unit})
        <input autoFocus inputMode="decimal" required value={draft} disabled={busy || retry}
          onChange={event=>setDraft(event.target.value)} />
      </label>
      <p>Current value {display(editing)}. Only new offers will use the new value.</p>
      <div className="form-actions">
        <button disabled={busy}>{retry ? "Retry same change" : "Save"}</button>
        <button type="button" disabled={busy} onClick={()=>{intent.current.acknowledged();setRetry(false);setEditing(null);setMessage("");}}>Cancel</button>
      </div>
    </form>}
    <section className="table-card">
      <h2>Targeting fees</h2>
      <p>Select a value to edit. Fees use the buyer’s maximum budget. 1 HC = $2.</p>
      <div className="table-scroll"><table>
        <thead><tr><th>Maximum budget</th>{plans.map(plan=><th key={plan}>{plan}</th>)}</tr></thead>
        <tbody>{rates.fees.map((row,i)=><tr key={i}>
          <td>{band(rates.fees,i)}</td>
          {plans.map(plan=><td key={plan}>{editButton({label:`${plan} fee · ${band(rates.fees,i)}`,field:"fee",plan,
            value:row[`${plan}_minor`]/200,unit:"HC",upper_minor:row.upper_minor})}</td>)}
        </tr>)}</tbody>
      </table></div>
      <p>Contact fee {editButton({label:"Contact fee",field:"contact_percent",unit:"%",value:rates.contact_percent})}
        {" "}· Remaining fee at PIN {100-rates.contact_percent}%. Pro and Elite pay only on a win for budgets up to $100.</p>
    </section>
    <section className="table-card">
      <h2>Deposit discounts and complimentary rewards</h2>
      <p>Discounts apply to budgets up to $400. Deposits under $20 use the standard fee.</p>
      <div className="table-scroll"><table>
        <thead><tr><th>Plan</th><th>$20–$39.99</th><th>$40+</th><th>Reward per complimentary lead</th></tr></thead>
        <tbody>{[...rates.plans].sort((a,b)=>plans.findIndex(plan=>plan===a.plan)-plans.findIndex(plan=>plan===b.plan)).map(row=><tr key={row.plan}>
          <td>{row.plan}</td>
          {(["middle_discount","high_discount"] as const).map(field=><td key={field}>{editButton({
            label:`${row.plan} discount · ${field==="middle_discount"?"$20–$39.99":"$40+"}`,
            plan:row.plan,field,value:row[field]/10,unit:"%"})}</td>)}
          <td>{row.plan==="free" ? "$0.00" : editButton({label:`${row.plan} complimentary reward`,
            field:"complimentary_reward",plan:row.plan,value:row.complimentary_reward/100,unit:"USD"})}</td>
        </tr>)}</tbody>
      </table></div>
    </section>
    <section className="table-card">
      <h2>Paid lead rewards</h2>
      <p>Each losing seller who paid a fee contributes {editButton({label:"Losing seller reward share",
        field:"losing_percent",value:rates.losing_percent,unit:"%"})} of the winner’s amount.</p>
      <table><thead><tr><th>Maximum budget</th><th>Winner</th><th>Each eligible losing seller</th></tr></thead>
        <tbody>{rates.rewards.map((row,i)=><tr key={i}>
          <td>{band(rates.rewards,i)}</td>
          <td>{editButton({label:`Winner reward · ${band(rates.rewards,i)}`,field:"winner_minor",
            value:row.winner_minor/100,unit:"USD",upper_minor:row.upper_minor})}</td>
          <td>${(row.winner_minor*rates.losing_percent/10000).toFixed(6).replace(/0{1,4}$/, "")}</td>
        </tr>)}</tbody>
      </table>
    </section>
  </section>;
}

