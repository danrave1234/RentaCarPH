"use client";

import { useMemo, useState } from "react";
import { IconCash as Banknote, IconDownload as Download, IconBuildingBank as Landmark, IconRotate as RotateCcw, IconWallet as Wallet } from "@tabler/icons-react";
import {
  ledgerEventColumns,
  ledgerEvents,
  paymentStatuses,
  formatDateTimeShort,
  ledgerPayment,
  formatPHP,
  formatStatusLabel,
} from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import { useQueryParam } from "@/lib/use-query-param";
import {
  loadPayments,
  matches,
  useAction,
  useResource,
  type Payment,
} from "@/lib/data";
import { exportRows } from "@/lib/export";
import {
  Details,
  Hero,
  Metrics,
  Modal,
  Notice,
  PagedTable,
  Pill,
  SearchBox,
  Section,
  Select,
} from "@/components/ui";

const methods: Record<string, string> = {
  gcash: "GCash",
  maya: "Maya",
  card: "Card",
  qrph: "QR Ph",
  qr_ph: "QR Ph",
};
export default function Transactions() {
  const source = useResource(loadPayments),
    data = source.data ?? [],
    action = useAction();
  const [query, setQuery] = useState(""),
    [method, setMethod] = useState(""),
    [refundNotice, setRefundNotice] = useState(""),
    [target, setTarget] = useState<Payment | null>(null);
  const [status, setStatus] = useQueryParam("status", paymentStatuses);
  const rows = useMemo(() => data.filter(
    (p) =>
      (!method || p.method === method) &&
      (!status || p.status === status) &&
      (!query || matches(
        query,
        p.payment_ref,
        p.booking?.booking_ref,
        p.vendor?.business_name,
        p.renter?.full_name,
      )),
  ).map(ledgerPayment), [data, method, status, query]);
  const totals = useMemo(() => data.reduce((sums, p) => {
    if (p.status === "paid") {
      sums[0] += p.amount;
      sums[1] += p.platform_commission;
      sums[2] += p.vendor_net;
    } else if (p.status === "refunded") {
      sums[3] += p.amount;
    }
    return sums;
  }, [0, 0, 0, 0]), [data]);
  const csv = () =>
    exportRows(
      "RentaCarPH-transactions",
      [
        "Payment Ref",
        "Booking Ref",
        "Vendor",
        "Renter",
        "Method",
        "Gross amount (PHP)",
        "Commission (PHP)",
        "Vendor payout (PHP)",
        "Status",
        ...ledgerEventColumns,
      ],
      rows.map((p) => [
        p.payment_ref,
        p.booking?.booking_ref,
        p.vendor?.business_name,
        p.renter?.full_name,
        methods[p.method] ?? p.method,
        p.amount,
        p.platform_commission,
        p.vendor_net,
        p.status,
        ...ledgerEvents(p),
      ]),
    );
  return (
    <>
      <Hero
        title="Transaction Monitoring"
        description="Track rental payments, platform commission, vendor payouts, and refunds."
      />
      <Metrics
        loading={!source.data && !source.error}
        items={[
          "Gross Volume",
          "Platform Commission (10%)",
          "Vendor Payouts",
          "Refunded",
        ].map((label, i) => ({
          label,
          value: source.data ? formatPHP(totals[i], true) : "—",
          icon: [Wallet, Landmark, Banknote, RotateCcw][i],
        }))}
      />
      <Section
        title="Payment ledger"
        action={
          <button
            className="button secondary"
            disabled={!rows.length}
            onClick={csv}
          >
            <Download size={15} />
            Export CSV
          </button>
        }
      >
        <div className="filters">
          <SearchBox
            value={query}
            change={setQuery}
            placeholder="Search transaction, booking, or account"
          />
          <Select
            label="Method"
            all="All methods"
            value={method}
            change={setMethod}
            options={[
              ...new Set([
                "gcash",
                "maya",
                "card",
                "qrph",
                ...data.map((p) => p.method),
              ]),
            ].map((m) => [m, methods[m] ?? formatStatusLabel(m)])}
          />
          <Select
            label="Status"
            all="All statuses"
            value={status}
            change={setStatus}
            options={[...paymentStatuses]}
          />
        </div>
        <Notice error={source.error} retry={source.refresh} />
        {refundNotice && <p className="refund-notice" role="status">{refundNotice}</p>}
        {(source.data || !source.error) && (
          <PagedTable
            loading={!source.data}
            rows={rows}
            filterKey={[query, method, status].join("|")}
            heads={[
              "Payment / Booking",
              "Renter / Vendor",
              "Payment timeline (Cebu)",
              "Method",
              "Gross Amount",
              "Commission",
              "Vendor Payout",
              "Status",
              "Action",
            ]}
            render={(p) => (
              <>
                <td>
                  <strong className="ref">{p.payment_ref}</strong>
                  <small>{p.booking?.booking_ref}</small>
                </td>
                <td>
                  <strong>{p.renter?.full_name}</strong>
                  <small>{p.vendor?.business_name}</small>
                </td>
                <td>
                  {p.paid_at ? "Paid" : "Created"} {formatDateTimeShort(p.paid_at ?? p.created_at)}
                  {p.refunded_at && <small>Refunded {formatDateTimeShort(p.refunded_at)}</small>}
                </td>
                <td>{methods[p.method] ?? p.method}</td>
                <td>
                  {formatPHP(p.amount, true)}
                  {p.status === "refunded" && <small>Refunded {formatPHP(p.refundAmount, true)}</small>}
                </td>
                <td>{formatPHP(p.platform_commission, true)}</td>
                <td>{formatPHP(p.vendor_net, true)}</td>
                <td>
                  <Pill value={p.status} />
                </td>
                <td>
                  {p.status === "paid" ? (
                    <button
                      className="text-button"
                      onClick={() => {
                        setRefundNotice("");
                        setTarget(p);
                      }}
                    >
                      Simulate Refund
                    </button>
                  ) : (
                    "—"
                  )}
                </td>
              </>
            )}
          />
        )}
      </Section>
      {target && (
        <Modal
          title="Simulate refund?"
          sub={target.payment_ref}
          close={() => setTarget(null)}
          busy={action.busy}
        >
          <Details
            items={[
              ["Customer", target.renter?.full_name],
              ["Simulated refund amount", formatPHP(target.amount, true)],
            ]}
          />
          <p>This changes the ledger entry from Paid to Refunded. No money moves.</p>
          <Notice error={action.error} />
          <div className="actions">
            <button
              className="button danger"
              disabled={action.busy}
              onClick={() =>
                action.run(
                  async () => {
                    const r = await client().rpc("admin_refund_payment", {
                      p_payment_id: target.id,
                    });
                    if (r.error) throw r.error;
                  },
                  () => {
                    setRefundNotice(`Simulated refund recorded. ${target.payment_ref} is now Refunded.`);
                    setTarget(null);
                    source.refresh();
                  },
                )
              }
            >
              Record simulated refund
            </button>
            <button
              className="button secondary"
              disabled={action.busy}
              onClick={() => setTarget(null)}
            >
              Cancel
            </button>
          </div>
        </Modal>
      )}
    </>
  );
}
