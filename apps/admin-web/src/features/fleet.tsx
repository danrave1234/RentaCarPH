"use client";

import { useState } from "react";
import { IconCar as CarFront, IconStar as Star } from "@tabler/icons-react";
import { formatPHP, VEHICLE_CATEGORIES } from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import {
  checked,
  collect,
  matches,
  useAction,
  useResource,
  vehicleName,
} from "@/lib/data";
import {
  Details,
  Hero,
  Modal,
  Notice,
  PagedTable,
  Pill,
  SearchBox,
  Section,
  Select,
} from "@/components/ui";
import { Documents } from "@/components/documents";

const loadFleet = () =>
  collect(() =>
    client()
      .from("vehicles")
      .select("*,vendor:vendors(business_name)")
      .order("created_at", { ascending: false })
      .order("id"),
  );
type Vehicle = Awaited<ReturnType<typeof loadFleet>>[number];
export default function Fleet() {
  const source = useResource(loadFleet),
    action = useAction();
  const [query, setQuery] = useState(""),
    [status, setStatus] = useState(""),
    [category, setCategory] = useState("");
  const [inspect, setInspect] = useState<Vehicle | null>(null),
    [toggle, setToggle] = useState<Vehicle | null>(null);
  const data = source.data ?? [],
    rows = data.filter(
      (v) =>
        (!status || v.status === status) &&
        (!category || category === v.category) &&
        matches(query, vehicleName(v), v.plate_number, v.vendor?.business_name),
    );
  const off = (v: Vehicle) =>
    ["inactive", "in_maintenance", "maintenance"].includes(v.status);
  const availabilityAction = (v: Vehicle) =>
    off(v) ? "Make available" : "Remove from listings";
  async function changeAvailability(v: Vehicle) {
    const update = (status: string) =>
      client()
        .from("vehicles")
        .update({ status })
        .eq("id", v.id)
        .eq("status", v.status)
        .select("id")
        .single();
    let result = await update(off(v) ? "available" : "inactive");
    // Schemas without an inactive state use a maintenance state for unlisted vehicles.
    if (!off(v) && result.error?.code === "23514") {
      result = await update("in_maintenance");
      if (result.error?.code === "23514") result = await update("maintenance");
    }
    checked(result);
  }
  return (
    <>
      <Hero
        title="Vehicle Management"
        description="Inspect fleet documents and manage vehicle availability across vendors."
      />
      <Section title="Platform fleet">
        <div className="filters">
          <SearchBox
            value={query}
            change={setQuery}
            placeholder="Search vehicle, plate, or vendor"
          />
          <Select
            label="Category"
            value={category}
            change={setCategory}
            all="All categories"
            options={VEHICLE_CATEGORIES}
          />
          <Select
            label="Status"
            value={status}
            change={setStatus}
            all="All statuses"
            options={[
              ...new Set([
                "available",
                "on_rental",
                "in_maintenance",
                "inactive",
                ...data.map((v) => v.status),
              ]),
            ]}
          />
        </div>
        <Notice error={source.error} retry={source.refresh} />
        {!toggle && <Notice error={action.error} />}
        {(source.data || !source.error) && (
          <PagedTable
            loading={!source.data}
            rows={rows}
            filterKey={[query, category, status].join("|")}
            heads={[
              "Vehicle",
              "Vendor",
              "Category",
              "Daily rate",
              "Status",
              "Featured",
              "Actions",
            ]}
            render={(v) => (
              <>
                <td>
                  <div className="identity">
                    <span className="fleet-thumb">
                      {v.images[0] && /^https?:\/\//i.test(v.images[0]) ? (
                        <img alt="" src={v.images[0]} />
                      ) : (
                        <CarFront size={20} />
                      )}
                    </span>
                    <div>
                      <strong>{vehicleName(v)}</strong>
                      <small>
                        {v.plate_number} · {v.year}
                      </small>
                    </div>
                  </div>
                </td>
                <td>{v.vendor?.business_name}</td>
                <td>{v.category}</td>
                <td>{formatPHP(v.daily_rate)}</td>
                <td>
                  <Pill value={v.status} />
                </td>
                <td>
                  <button
                    className={
                      "star-toggle" + (v.is_featured ? " enabled" : "")
                    }
                    aria-pressed={v.is_featured}
                    aria-label={"Feature " + vehicleName(v)}
                    disabled={action.busy}
                    onClick={() =>
                      action.run(async () => {
                        checked(
                          await client()
                            .from("vehicles")
                            .update({ is_featured: !v.is_featured })
                            .eq("id", v.id)
                            .eq("is_featured", v.is_featured)
                            .select("id")
                            .single(),
                        );
                      }, source.refresh)
                    }
                  >
                    <Star
                      size={16}
                      fill={v.is_featured ? "currentColor" : "none"}
                    />
                    {v.is_featured ? "Yes" : "No"}
                  </button>
                </td>
                <td>
                  <div className="row-actions">
                    <button
                      className="labeled-action"
                      aria-label={"View OR/CR for " + v.plate_number}
                      onClick={() => setInspect(v)}
                    >
                      View OR/CR
                    </button>
                    <button
                      className="labeled-action"
                      aria-label={availabilityAction(v) + " · " + v.plate_number}
                      disabled={action.busy}
                      onClick={() => setToggle(v)}
                    >
                      {availabilityAction(v)}
                    </button>
                  </div>
                </td>
              </>
            )}
          />
        )}
      </Section>
      {inspect && (
        <Modal
          title="Vehicle documents"
          sub={vehicleName(inspect)}
          close={() => setInspect(null)}
        >
          <Details
            items={[
              ["Plate number", inspect.plate_number],
              ["Vendor", inspect.vendor?.business_name],
            ]}
          />
          <Documents type="vehicle" id={inspect.id} />
        </Modal>
      )}
      {toggle && (
        <Modal
          title={off(toggle)
            ? `Make ${toggle.plate_number} available?`
            : `Remove ${toggle.plate_number} from listings?`}
          sub={vehicleName(toggle)}
          close={() => setToggle(null)}
          busy={action.busy}
        >
          <p>
            {off(toggle)
              ? "Make this vehicle available for rental."
              : "Remove this vehicle from available rental listings."}
          </p>
          <Notice error={action.error} />
          <div className="actions">
            <button
              className="button primary"
              disabled={action.busy}
              onClick={() =>
                action.run(
                  () => changeAvailability(toggle),
                  () => {
                    setToggle(null);
                    source.refresh();
                  },
                )
              }
            >
              {availabilityAction(toggle)}
            </button>
            <button
              className="button secondary"
              disabled={action.busy}
              onClick={() => setToggle(null)}
            >
              Cancel
            </button>
          </div>
        </Modal>
      )}
    </>
  );
}
