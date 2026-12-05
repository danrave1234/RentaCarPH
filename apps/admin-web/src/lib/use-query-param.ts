"use client";

import { useSearchParams } from "next/navigation";

export function useQueryParam(name: string, allowed?: readonly string[]) {
  const params = useSearchParams();
  const value = params.get(name) ?? "";

  function setValue(value: string) {
    const url = new URL(window.location.href);
    if (value) url.searchParams.set(name, value);
    else url.searchParams.delete(name);
    window.history.replaceState(null, "", url);
  }

  const valid = !allowed || (params.getAll(name).length === 1 && allowed.includes(value));
  return [valid ? value : "", setValue] as const;
}
