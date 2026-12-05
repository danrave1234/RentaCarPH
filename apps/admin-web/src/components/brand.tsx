export function Brand({ dark = false }: { dark?: boolean }) {
  return (
    <div className={dark ? "brand brand-dark" : "brand"}>
      <img src={dark ? "/logo-crimson.png" : "/logo-white.png"} alt="RentaCarPH" />
      <small>Admin Portal</small>
    </div>
  );
}
