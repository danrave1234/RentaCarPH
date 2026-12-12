import type { Tables } from "./database.types";

export const paymentStatuses = ["paid", "pending", "refunded", "failed"] as const;
export const ledgerEventColumns = [
  "Created at (ISO 8601)",
  "Paid at (ISO 8601)",
  "Refund amount (PHP)",
  "Refunded at (ISO 8601)",
] as const;

type LedgerFields = Pick<Tables<"payments">,
  "amount" | "status" | "platform_commission" | "vendor_net" | "created_at" | "paid_at" | "refunded_at">;

export function ledgerEvents(p: LedgerFields & { refundAmount: number }) {
  return [p.created_at, p.paid_at ?? "", p.refundAmount, p.refunded_at ?? ""];
}

// Simulated refunds reverse the entire payment. Keep the original split in storage.
export function ledgerPayment<T extends LedgerFields>(payment: T) {
  const refunded = payment.status === "refunded";
  return {
    ...payment,
    refundAmount: refunded ? payment.amount : 0,
    platform_commission: refunded ? 0 : payment.platform_commission,
    vendor_net: refunded ? 0 : payment.vendor_net,
  };
}
