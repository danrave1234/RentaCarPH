"use client";

import { useState, type FormEvent } from "react";
import {
  IconRosetteDiscountCheck as BadgeCheck,
  IconBan as Ban,
  IconCheck as Check,
  IconPlayerPause as CirclePause,
  IconClockHour3 as Clock3,
  IconPencil as Pencil,
  IconPlus as Plus,
  IconShieldCheck as ShieldCheck,
  IconBuildingStore as Store,
  IconUserCheck as UserCheck,
  IconUsers as Users,
} from "@tabler/icons-react";
import { createClient } from "@supabase/supabase-js";
import {
  formatDateShort,
  type Database,
  type Tables,
} from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import { checked, collect, matches, useAction, useResource } from "@/lib/data";
import {
  Avatar,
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
  Tabs,
} from "@/components/ui";
import { Documents } from "@/components/documents";

const loadVendors = () =>
  collect(() =>
    client()
      .from("vendors")
      .select(
        "*,owner:profiles!vendors_owner_user_id_fkey(email,full_name,phone,avatar_url)",
      )
      .order("registered_at", { ascending: false })
      .order("id"),
  );
const loadRenters = () =>
  collect(() =>
    client()
      .from("profiles")
      .select("*")
      .eq("role", "renter")
      .order("created_at", { ascending: false })
      .order("id"),
  );
type Vendor = Awaited<ReturnType<typeof loadVendors>>[number];
type Renter = Tables<"profiles">;
const accountStates = ["active", "pending", "inactive"];
const vendorStatusConflict =
  "Another administrator changed this vendor’s status. Review its current status before trying again.";
const kycStates = ["verified", "pending", "unverified", "rejected"];
type ModalProps = { close: () => void; done: () => void };

function Review({
  target,
  type,
  close,
  done,
}: { target: Vendor | Renter; type: "vendor" | "renter" } & ModalProps) {
  const [reason, setReason] = useState("");
  const action = useAction();
  const vendor = "business_name" in target ? target : null,
    renter = "full_name" in target ? target : null;
  const state = vendor?.verification_status ?? renter!.kyc_status;
  function decide(decision: "verified" | "rejected") {
    void action.run(async () => {
      const result = await client().rpc("admin_review_verification", {
        p_target_type: type,
        p_target_id: target.id,
        p_decision: decision,
        ...(decision === "rejected" ? { p_reason: reason.trim() } : {}),
      });
      if (result.error) throw result.error;
    }, done);
  }
  return (
    <Modal
      title={vendor ? "Vendor verification" : "Renter KYC review"}
      sub={vendor?.business_name ?? renter?.full_name}
      avatar={
        <Avatar
          name={vendor?.business_name ?? renter?.full_name ?? ""}
          src={vendor ? vendor.logo_url : renter?.avatar_url}
          fallbackSrc={vendor?.owner?.avatar_url}
          size="large"
        />
      }
      close={close}
      busy={action.busy}
    >
      <Details
        items={[
          [
            "Email",
            vendor?.business_email ?? vendor?.owner?.email ?? renter?.email,
          ],
          [
            "Phone",
            vendor?.business_phone ?? vendor?.owner?.phone ?? renter?.phone,
          ],
          ["Address", vendor?.business_address ?? renter?.address],
          ["Verification", <Pill key="kyc" value={state} />],
        ]}
      />
      <Documents type={type} id={target.id} />
      {renter?.kyc_rejection_reason && (
        <p>Last rejection reason: {renter.kyc_rejection_reason}</p>
      )}
      <label>
        Reason for rejection
        <textarea
          value={reason}
          onChange={(e) => setReason(e.target.value)}
          placeholder="Explain what needs to be corrected"
        />
      </label>
      <Notice error={action.error} />
      <div className="actions">
        <button
          className="button primary"
          disabled={action.busy || state === "verified"}
          onClick={() => decide("verified")}
        >
          <Check size={16} />
          {vendor ? "Approve & Verify Vendor" : "Approve KYC"}
        </button>
        <button
          className="button danger"
          disabled={action.busy || !reason.trim()}
          onClick={() => decide("rejected")}
        >
          {vendor ? "Reject Verification" : "Reject KYC"}
        </button>
      </div>
      {renter && (
        <div className="modal-section">
          <h3>Account access</h3>
          <div className="actions">
            <Pill value={renter.is_active ? "active" : "inactive"} />
            <button
              className="button secondary"
              disabled={action.busy}
              onClick={() =>
                action.run(async () => {
                  checked(
                    await client()
                      .from("profiles")
                      .update({ is_active: !renter.is_active })
                      .eq("id", renter.id)
                      .eq("role", "renter")
                      .eq("is_active", renter.is_active)
                      .select("id")
                      .single(),
                  );
                }, done)
              }
            >
              {renter.is_active ? "Suspend renter" : "Reactivate renter"}
            </button>
          </div>
        </div>
      )}
    </Modal>
  );
}

function VendorForm({ vendor, close, done }: { vendor?: Vendor } & ModalProps) {
  const [name, setName] = useState(vendor?.business_name ?? ""),
    [email, setEmail] = useState(
      vendor?.business_email ?? vendor?.owner?.email ?? "",
    );
  const [phone, setPhone] = useState(vendor?.business_phone ?? ""),
    [address, setAddress] = useState(vendor?.business_address ?? "");
  const [owner, setOwner] = useState(""),
    [password, setPassword] = useState(""),
    [status, setStatus] = useState("pending");
  const action = useAction();
  async function save(event: FormEvent) {
    event.preventDefault();
    await action.run(async () => {
      const db = client(),
        business = {
          business_name: name.trim(),
          business_email: email.trim(),
          business_address: address.trim(),
          business_phone: phone.trim() || null,
        };
      if (!business.business_name || !business.business_address)
        throw new Error("Enter a business name and address.");
      if (vendor) {
        checked(
          await db
            .from("vendors")
            .update(business)
            .eq("id", vendor.id)
            .select("id")
            .single(),
        );
        return;
      }
      const lookup = () =>
        db
          .from("profiles")
          .select("id,role")
          .eq("email", email.trim().toLowerCase())
          .maybeSingle();
      const before = await lookup();
      if (before.error) throw before.error;
      if (before.data && before.data.role !== "vendor")
        throw new Error("This email belongs to a different account role.");
      let ownerId = before.data?.id;
      if (ownerId) {
        const existing = await db
          .from("vendors")
          .select("id")
          .eq("owner_user_id", ownerId)
          .maybeSingle();
        if (existing.error) throw existing.error;
        if (existing.data)
          throw new Error(
            "This vendor is already registered. Edit its existing record.",
          );
      } else {
        const registration = createClient<Database>(
          process.env.NEXT_PUBLIC_SUPABASE_URL!,
          process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
          {
            auth: {
              persistSession: false,
              autoRefreshToken: false,
              detectSessionInUrl: false,
              storageKey: "admin-vendor-registration",
            },
          },
        );
        const signup = await registration.auth.signUp({
          email: email.trim(),
          password,
          options: {
            data: {
              role: "vendor",
              full_name: owner.trim(),
              phone: phone.trim(),
              business_name: name.trim(),
              business_address: address.trim(),
            },
          },
        });
        if (signup.error) throw signup.error;
        const profile = await lookup();
        if (profile.error) throw profile.error;
        if (!profile.data || profile.data.role !== "vendor")
          throw new Error(
            "Registration was requested. Confirm the vendor email and retry with the same address.",
          );
        ownerId = profile.data.id;
      }
      const linked = await db
        .from("vendors")
        .select("id,account_status")
        .eq("owner_user_id", ownerId)
        .maybeSingle();
      if (linked.error) throw linked.error;
      if (linked.data) {
        // Signup can create this row before the registration form finishes.
        if (linked.data.account_status === "inactive" && status !== "inactive")
          throw new Error(vendorStatusConflict);
        const result = await db
          .from("vendors")
          .update({ ...business, account_status: status })
          .eq("id", linked.data.id)
          .eq("account_status", linked.data.account_status)
          .select("id")
          .maybeSingle();
        if (result.error) throw result.error;
        if (!result.data) throw new Error(vendorStatusConflict);
      } else
        checked(
          await db
            .from("vendors")
            .insert({ ...business, account_status: status, owner_user_id: ownerId })
            .select("id")
            .single(),
        );
    }, done);
  }
  return (
    <Modal
      title={vendor ? "Edit vendor" : "Add New Vendor"}
      sub={vendor?.business_name}
      avatar={vendor && (
        <Avatar
          name={vendor.business_name}
          src={vendor.logo_url}
          fallbackSrc={vendor.owner?.avatar_url}
          size="large"
        />
      )}
      close={close}
      busy={action.busy}
    >
      <form onSubmit={save} className="form-grid">
        <label>
          Business name
          <input
            required
            value={name}
            onChange={(e) => setName(e.target.value)}
          />
        </label>
        <label>
          Email address
          <input
            required
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />
        </label>
        {!vendor && (
          <>
            <label>
              Owner name
              <input
                required
                value={owner}
                onChange={(e) => setOwner(e.target.value)}
              />
            </label>
            <label>
              Initial password
              <input
                required
                type="password"
                autoComplete="new-password"
                minLength={8}
                value={password}
                onChange={(e) => setPassword(e.target.value)}
              />
            </label>
          </>
        )}
        <label>
          Contact number
          <input
            type="tel"
            value={phone}
            onChange={(e) => setPhone(e.target.value)}
          />
        </label>
        {!vendor && (
          <Select
            label="Account status"
            value={status}
            change={setStatus}
            options={accountStates}
          />
        )}
        <label className="wide">
          Business address
          <input
            required
            value={address}
            onChange={(e) => setAddress(e.target.value)}
          />
        </label>
        <div className="wide">
          <Notice error={action.error} />
          <button className="button primary" disabled={action.busy}>
            {action.busy
              ? "Saving…"
              : vendor
                ? "Save changes"
                : "Create vendor"}
          </button>
        </div>
      </form>
    </Modal>
  );
}

function VendorStatusForm({
  vendor, close, done, refresh,
}: { vendor: Vendor; refresh: () => void } & ModalProps) {
  const previousStatus = vendor.account_status;
  const [status, setStatus] = useState(previousStatus === "active" ? "inactive" : "active");
  const action = useAction();
  function changeStatus() {
    void action.run(async () => {
      const result = await client()
        .from("vendors")
        .update({ account_status: status })
        .eq("id", vendor.id)
        .eq("account_status", previousStatus)
        .select("id")
        .maybeSingle();
      if (result.error) throw result.error;
      if (!result.data) {
        refresh();
        throw new Error(vendorStatusConflict);
      }
    }, done);
  }
  return (
    <Modal title="Change vendor status" sub={vendor.business_name} close={close} busy={action.busy}>
      <Pill value={previousStatus} />
      <Select
        label="New account status"
        value={status}
        change={setStatus}
        options={accountStates.filter((value) => value !== previousStatus)}
      />
      <Notice error={action.error} />
      <div className="actions">
        <button
          className={status === "inactive" ? "button danger" : "button primary"}
          disabled={action.busy}
          onClick={changeStatus}
        >
          Save status change
        </button>
        <button className="button secondary" disabled={action.busy} onClick={close}>Cancel</button>
      </div>
    </Modal>
  );
}

export function Vendors() {
  const source = useResource(loadVendors),
    data = source.data ?? [];
  const [query, setQuery] = useState(""),
    [status, setStatus] = useState(""),
    [permitFilter, setPermitFilter] = useState(""),
    [sort, setSort] = useState("new");
  const [dialog, setDialog] = useState<
    | { mode: "review" | "edit" | "status"; row: Vendor }
    | { mode: "add" }
    | null
  >(null);
  const close = () => setDialog(null),
    done = () => {
      close();
      source.refresh();
    };
  const pendingPermits = data.filter((v) => v.verification_status === "pending");
  const rows = (permitFilter === "pending" ? pendingPermits : data).filter(
    (v) =>
      (!status || v.account_status === status) &&
      matches(query, v.business_name, v.business_email, v.owner?.email),
  );
  if (sort === "name")
    rows.sort((a, b) => a.business_name.localeCompare(b.business_name));
  return (
    <>
      <Hero
        title="Vendor Management"
        description="Manage and monitor vendor accounts, information, and operational status on RentaCarPH."
      />
      <Metrics
        loading={!source.data && !source.error}
        items={[
          {
            label: "Total Vendors",
            value: source.data ? data.length : "—",
            icon: Store,
          },
          ...accountStates.map((s, i) => ({
            label: ["Active Vendors", "Pending", "Inactive"][i],
            value: source.data
              ? data.filter((v) => v.account_status === s).length
              : "—",
            icon: [BadgeCheck, Clock3, CirclePause][i],
          })),
        ]}
      />
      <Section
        title="Vendor directory"
        action={
          <button
            className="button primary"
            onClick={() => setDialog({ mode: "add" })}
          >
            <Plus size={16} />
            Add New Vendor
          </button>
        }
      >
        <div className="filters">
          <SearchBox
            value={query}
            change={setQuery}
            placeholder="Search vendor (name or email)..."
          />
          <Select
            label="Status"
            all="All statuses"
            value={status}
            change={setStatus}
            options={accountStates}
          />
          <Select
            label="Sort by"
            value={sort}
            change={setSort}
            options={[
              ["new", "Newest"],
              ["name", "Name A-Z"],
            ]}
          />
        </div>
        <Tabs
          all="All vendors"
          items={[["pending", `Pending permits (${source.data ? pendingPermits.length : "…"})`]]}
          value={permitFilter}
          change={setPermitFilter}
        />
        <Notice error={source.error} retry={source.refresh} />
        {(source.data || !source.error) && (
          <PagedTable
            loading={!source.data}
            rows={rows}
            filterKey={[query, status, permitFilter, sort].join("|")}
            heads={[
              "#",
              "Vendor Name",
              "Email Address",
              "Contact Number",
              "Registered Date",
              "Status",
              "Actions",
            ]}
            render={(v, i) => (
              <>
                <td>{i + 1}</td>
                <td>
                  <div className="identity">
                    <Avatar
                      name={v.business_name}
                      src={v.logo_url}
                      fallbackSrc={v.owner?.avatar_url}
                    />
                    <strong>{v.business_name}</strong>
                  </div>
                </td>
                <td>{v.business_email ?? v.owner?.email}</td>
                <td>{v.business_phone ?? v.owner?.phone ?? "—"}</td>
                <td>{formatDateShort(v.registered_at)}</td>
                <td>
                  <Pill value={v.account_status} />
                </td>
                <td>
                  <div className="row-actions">
                    <button
                      className="labeled-action"
                      aria-label={"Review permit for " + v.business_name}
                      onClick={() => setDialog({ mode: "review", row: v })}
                    >
                      Review permit
                    </button>
                    <button
                      aria-label={"Edit " + v.business_name}
                      title="Edit vendor details"
                      onClick={() => setDialog({ mode: "edit", row: v })}
                    >
                      <Pencil size={15} />
                    </button>
                    <button
                      aria-label={"Change account status for " + v.business_name}
                      title="Change account status"
                      onClick={() => setDialog({ mode: "status", row: v })}
                    >
                      {v.account_status === "active" ? <Ban size={15} /> : <UserCheck size={15} />}
                    </button>
                  </div>
                </td>
              </>
            )}
          />
        )}
      </Section>
      {dialog?.mode === "add" && <VendorForm close={close} done={done} />}
      {dialog?.mode === "edit" && (
        <VendorForm vendor={dialog.row} close={close} done={done} />
      )}
      {dialog?.mode === "review" && (
        <Review type="vendor" target={dialog.row} close={close} done={done} />
      )}
      {dialog?.mode === "status" && (
        <VendorStatusForm vendor={dialog.row} close={close} done={done} refresh={source.refresh} />
      )}
    </>
  );
}
export function Customers() {
  const source = useResource(loadRenters),
    data = source.data ?? [];
  const [query, setQuery] = useState(""),
    [status, setStatus] = useState(""),
    [target, setTarget] = useState<Renter | null>(null);
  const rows = data.filter(
    (r) =>
      (!status || r.kyc_status === status) &&
      matches(query, r.full_name, r.email, r.phone, r.address),
  );
  const counts = [
    data.length,
    data.filter((r) => r.kyc_status === "verified").length,
    data.filter((r) => r.kyc_status === "pending").length,
    data.filter((r) => ["unverified", "rejected"].includes(r.kyc_status))
      .length,
  ];
  return (
    <>
      <Hero
        title="Customer Management"
        description="Review renter identity documents and manage account access."
      />
      <Metrics
        loading={!source.data && !source.error}
        items={[
          "Total Customers",
          "Verified",
          "Pending KYC",
          "Unverified/Rejected",
        ].map((label, i) => ({
          label,
          value: source.data ? counts[i] : "—",
          icon: [Users, UserCheck, Clock3, ShieldCheck][i],
          onClick: label === "Pending KYC" ? () => setStatus("pending") : undefined,
        }))}
      />
      <Section title="Renter directory">
        <div className="filters">
          <SearchBox
            value={query}
            change={setQuery}
            placeholder="Search by name, email, or phone"
          />
        </div>
        <Tabs
          items={kycStates}
          value={status}
          change={setStatus}
          all="All renters"
        />
        <Notice error={source.error} retry={source.refresh} />
        {(source.data || !source.error) && (
          <PagedTable
            loading={!source.data}
            rows={rows}
            filterKey={query + status}
            heads={[
              "Name",
              "Email",
              "Phone",
              "Address",
              "KYC Status",
              "Account Status",
              "Action",
            ]}
            render={(r) => (
              <>
                <td>
                  <div className="identity">
                    <Avatar name={r.full_name} src={r.avatar_url} />
                    <strong>{r.full_name}</strong>
                  </div>
                </td>
                <td>{r.email}</td>
                <td>{r.phone ?? "—"}</td>
                <td>{r.address ?? "—"}</td>
                <td>
                  <Pill value={r.kyc_status} />
                </td>
                <td>
                  <Pill value={r.is_active ? "active" : "inactive"} />
                </td>
                <td>
                  <button className="text-button" onClick={() => setTarget(r)}>
                    Review KYC
                  </button>
                </td>
              </>
            )}
          />
        )}
      </Section>
      {target && (
        <Review
          type="renter"
          target={target}
          close={() => setTarget(null)}
          done={() => {
            setTarget(null);
            source.refresh();
          }}
        />
      )}
    </>
  );
}
