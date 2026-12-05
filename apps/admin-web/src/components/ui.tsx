"use client";

import {
  Children,
  cloneElement,
  isValidElement,
  useEffect,
  useId,
  useRef,
  useState,
  type ReactElement,
  type ReactNode,
} from "react";
import {
  ArrowRight,
  ChevronLeft,
  ChevronRight,
  FileSearch,
  LoaderCircle,
  Search,
  X,
  type LucideIcon,
} from "lucide-react";
import Link from "next/link";
import { formatStatusLabel, getStatusTone } from "@rentacarph/shared";

export function Hero({
  title,
  description,
  children,
  car = false,
}: {
  title: string;
  description?: string;
  children?: ReactNode;
  car?: boolean;
}) {
  return (
    <section className={"hero" + (car ? " with-car" : "")}>
      <div className="road-lines" aria-hidden="true" />
      <div className="hero-copy">
        {children}
        <h1>{title}</h1>
        {description && <p>{description}</p>}
      </div>
      {car && <img src="/fleet-car.webp" className="hero-car" alt="" />}
    </section>
  );
}
export function Section({
  title,
  children,
  action,
}: {
  title: string;
  children: ReactNode;
  action?: ReactNode;
}) {
  return (
    <section className="panel">
      <div className="panel-head">
        <h2>{title}</h2>
        {action}
      </div>
      {children}
    </section>
  );
}
export function ViewAll({
  href,
  onClick,
}: {
  href?: string;
  onClick?: () => void;
}) {
  const content = (
    <>
      View all <ArrowRight size={14} />
    </>
  );
  return href ? (
    <Link className="text-button" href={href}>
      {content}
    </Link>
  ) : (
    <button className="text-button" onClick={onClick}>
      {content}
    </button>
  );
}
export type Metric = { label: string; value: ReactNode; icon: LucideIcon };
export function Metrics({ items }: { items: Metric[] }) {
  return (
    <div
      className="metrics"
      style={{ "--count": items.length } as React.CSSProperties}
    >
      {items.map(({ label, value, icon: Icon }) => (
        <div className="metric" key={label}>
          <span className="icon-box">
            <Icon size={20} strokeWidth={1.7} />
          </span>
          <span className="metric-value">{value}</span>
          <span className="metric-label">{label}</span>
        </div>
      ))}
    </div>
  );
}
export function Pill({ value }: { value: string }) {
  return (
    <span className={"pill " + getStatusTone(value)}>
      <i />
      {formatStatusLabel(value)}
    </span>
  );
}
export function SearchBox({
  value,
  change,
  placeholder,
}: {
  value: string;
  change: (v: string) => void;
  placeholder: string;
}) {
  return (
    <div className="search-box">
      <Search size={17} />
      <input
        type="search"
        aria-label={placeholder}
        placeholder={placeholder}
        value={value}
        onChange={(e) => change(e.target.value)}
      />
    </div>
  );
}
export function Select({
  label,
  value,
  change,
  options,
  all,
}: {
  label: string;
  value: string;
  change: (v: string) => void;
  options: readonly (string | readonly [string, string])[];
  all?: string;
}) {
  return (
    <label className="filter-label">
      {label}
      <select value={value} onChange={(e) => change(e.target.value)}>
        {all && <option value="">{all}</option>}
        {options.map((o) => {
          const [v, l] = typeof o === "string" ? [o, formatStatusLabel(o)] : o;
          return (
            <option key={v} value={v}>
              {l}
            </option>
          );
        })}
      </select>
    </label>
  );
}
export function Tabs({
  items,
  value,
  change,
  all = "All",
}: {
  items: readonly string[];
  value: string;
  change: (s: string) => void;
  all?: string;
}) {
  return (
    <div className="tabs">
      {["", ...items].map((s) => (
        <button
          className={value === s ? "selected" : ""}
          aria-pressed={value === s}
          key={s}
          onClick={() => change(s)}
        >
          {s ? formatStatusLabel(s) : all}
        </button>
      ))}
    </div>
  );
}
function labelRowCells(node: ReactNode, heads: string[]): ReactNode {
  return Children.map(node, (row) => {
    if (!isValidElement<{ children?: ReactNode }>(row)) return row;
    let col = 0;
    const labeledCells = Children.map(row.props.children, (cell) => {
      if (!isValidElement<Record<string, unknown>>(cell)) return cell;
      const idx = col++;
      if (cell.type === "td" && !("data-label" in cell.props)) {
        return cloneElement(cell as ReactElement<Record<string, unknown>>, {
          "data-label": heads[idx] ?? "",
        });
      }
      return cell;
    });
    return cloneElement(row, undefined, labeledCells);
  });
}

export function Table({
  heads,
  children,
}: {
  heads: string[];
  children: ReactNode;
}) {
  return (
    <div className="table-scroll">
      <table className="responsive-table">
        <thead>
          <tr>
            {heads.map((h) => (
              <th key={h} scope="col">
                {h}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>{labelRowCells(children, heads)}</tbody>
      </table>
    </div>
  );
}
export function Empty({
  text = "No records match your filters.",
}: {
  text?: string;
}) {
  return (
    <div className="empty">
      <FileSearch aria-hidden size={22} />
      {text}
    </div>
  );
}
export function Notice({
  error,
  retry,
}: {
  error: string;
  retry?: () => void;
}) {
  return error ? (
    <div className="error-box" role="alert">
      {error}
      {retry && <button onClick={retry}>Try again</button>}
    </div>
  ) : null;
}
export function Load({
  data,
  error,
  refresh,
}: {
  data: unknown;
  error: string;
  refresh: () => void;
}) {
  return (
    <>
      {error ? (
        <Notice error={error} retry={refresh} />
      ) : data === null ? (
        <div className="loading" role="status">
          <LoaderCircle size={19} />
          Loading records…
        </div>
      ) : null}
    </>
  );
}
export function PagedTable<T extends { id: string }>({
  rows,
  heads,
  render,
  pageSize = 10,
  filterKey = "",
}: {
  rows: T[];
  heads: string[];
  render: (row: T, index: number) => ReactNode;
  pageSize?: number;
  filterKey?: string;
}) {
  const [page, setPage] = useState(0);
  useEffect(() => setPage(0), [filterKey]);
  const pages = Math.max(1, Math.ceil(rows.length / pageSize));
  const current = Math.min(page, pages - 1),
    start = current * pageSize;
  return (
    <>
      <Table heads={heads}>
        {rows.slice(start, start + pageSize).map((row, i) => (
          <tr key={row.id}>{render(row, start + i)}</tr>
        ))}
      </Table>
      {!rows.length ? (
        <Empty />
      ) : (
        <div className="pagination no-print">
          <span>
            {start + 1}–{Math.min(start + pageSize, rows.length)} of{" "}
            {rows.length}
          </span>
          <div>
            <button
              aria-label="Previous page"
              disabled={!current}
              onClick={() => setPage(current - 1)}
            >
              <ChevronLeft size={16} />
            </button>
            <span>
              {current + 1} / {pages}
            </span>
            <button
              aria-label="Next page"
              disabled={current === pages - 1}
              onClick={() => setPage(current + 1)}
            >
              <ChevronRight size={16} />
            </button>
          </div>
        </div>
      )}
    </>
  );
}
export function Modal({
  title,
  sub,
  close,
  children,
  busy = false,
}: {
  title: string;
  sub?: string;
  close: () => void;
  children: ReactNode;
  busy?: boolean;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  useEffect(() => {
    const el = dialog.current;
    el?.showModal();
    return () => el?.close();
  }, []);
  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      className="modal"
      onCancel={(e) => {
        e.preventDefault();
        if (!busy) close();
      }}
      onClick={(e) => {
        if (e.target === dialog.current && !busy) close();
      }}
    >
      <div className="modal-inner">
        <div className="modal-head">
          <div>
            <h2 id={titleId}>{title}</h2>
            {sub && <p>{sub}</p>}
          </div>
          <button
            type="button"
            aria-label="Close dialog"
            disabled={busy}
            className="icon-button"
            onClick={close}
          >
            <X size={19} />
          </button>
        </div>
        {children}
      </div>
    </dialog>
  );
}
export function Details({ items }: { items: [string, ReactNode][] }) {
  return (
    <dl className="details">
      {items.map(([key, val]) => (
        <div key={key}>
          <dt>{key}</dt>
          <dd>{val ?? "—"}</dd>
        </div>
      ))}
    </dl>
  );
}
export function Initial({ name }: { name: string }) {
  return (
    <span className="initial" aria-hidden>
      {name
        .trim()
        .split(/\s+/)
        .slice(0, 2)
        .map((n) => n[0])
        .join("")
        .toUpperCase()}
    </span>
  );
}
