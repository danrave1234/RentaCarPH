export function RentaCarLogo({ dark = false }: { dark?: boolean }) {
  return (
    <img
      src={dark ? "/logo-crimson.png" : "/logo-white.png"}
      alt="RentaCarPH"
      className="h-10 sm:h-11 w-auto object-contain"
    />
  );
}
