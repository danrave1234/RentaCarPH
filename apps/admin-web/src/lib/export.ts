import { downloadCsv } from "@rentacarph/shared";

export function exportRows(
  name: string,
  headers: string[],
  rows: (string | number | null | undefined)[][],
) {
  downloadCsv(
    name,
    headers,
    rows.map((row) =>
      row.map((cell) =>
        typeof cell === "string" && /^\s*[=+@-]|^[\t\r\n]/.test(cell)
          ? "'" + cell
          : cell,
      ),
    ),
  );
}
