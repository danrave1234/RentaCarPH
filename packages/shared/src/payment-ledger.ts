import type { Tables } from "./database.types";

// Simulated refunds reverse the entire payment. Keep the original split in storage.
export function ledgerPayment<T extends Tables<"payments">>(payment: T) {
  const refunded = payment.status === "refunded";
  return {
    ...payment,
    refundAmount: refunded ? payment.amount : 0,
    platform_commission: refunded ? 0 : payment.platform_commission,
    vendor_net: refunded ? 0 : payment.vendor_net,
  };
}
