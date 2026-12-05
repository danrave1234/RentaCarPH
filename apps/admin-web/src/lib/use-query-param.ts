"use client";

import { useSearchParams } from "next/navigation";

export function useQueryParam(name: string) {
  const params = useSearchParams();

  function setValue(value: string) {
    const url = new URL(window.location.href);
    if (value) url.searchParams.set(name, value);
    else url.searchParams.delete(name);
    window.history.replaceState(null, "", url);
  }

  return [params.get(name) ?? "", setValue] as const;
}
