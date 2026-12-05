export function RentaCarLogo({ dark = false }: { dark?: boolean }) {
  return (
    <span className={`inline-flex flex-col items-start select-none ${dark ? "text-[#990000]" : "text-white"}`}>
      <svg viewBox="0 0 128 30" className="w-24 h-5 -mb-1" aria-hidden="true">
        <path
          fill="currentColor"
          d="M2 24c11-5 21-7 32-9C48 3 68 0 88 5c8 2 14 6 21 11l15 4 2 4-21-3C91 10 81 7 64 8c-11 1-19 4-29 11L2 26z"
        />
        <path d="M17 26c32-8 65-9 93-3" fill="none" stroke="currentColor" strokeWidth="2" />
      </svg>
      <span className="inline-flex items-center gap-1 text-2xl font-black italic tracking-tight leading-none">
        RentaCar
        <span
          className={`not-italic text-xs font-extrabold px-1.5 py-0.5 rounded -skew-x-6 tracking-normal ${
            dark ? "bg-[#990000] text-white" : "bg-white text-[#990000]"
          }`}
        >
          PH
        </span>
      </span>
    </span>
  );
}
