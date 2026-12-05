export function Brand() {
  return (
    <div className="brand" aria-label="RentaCarPH Admin Portal">
      <svg aria-hidden="true" viewBox="0 0 148 29">
        <path
          fill="currentColor"
          d="M3 25c12-6 24-7 36-9C53 5 66 2 83 3c12 0 24 4 37 12l14 3c7 1 11 3 13 6-10-3-21-5-30-5C103 10 94 7 81 7c-14-1-28 4-39 13-16 0-27 2-39 5Z"
        />
        <path
          fill="currentColor"
          d="M48 18c12-7 23-9 35-8l-4 4c-11 0-20 2-31 4Zm37-8c10 1 19 4 27 9l-26-4Z"
        />
      </svg>
      <div className="wordmark">
        RentaCar<span>PH</span>
      </div>
      <small>Admin Portal</small>
    </div>
  );
}
