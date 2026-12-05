import { createServerClient, type SetAllCookies } from "@supabase/ssr";
import type { Database } from "@rentacarph/shared";
import { NextResponse, type NextRequest } from "next/server";

export async function middleware(request: NextRequest) {
  let response = NextResponse.next({ request });
  if (!request.cookies.getAll().some((cookie) => cookie.name.startsWith("sb-"))) return response;
  const db = createServerClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll: () => request.cookies.getAll(),
        setAll(cookies: Parameters<SetAllCookies>[0]) {
          for (const { name, value } of cookies)
            request.cookies.set(name, value);
          response = NextResponse.next({ request });
          for (const { name, value, options } of cookies)
            response.cookies.set(name, value, options);
        },
      },
    },
  );
  await db.auth.getUser();
  return response;
}

export const config = {
  matcher: [
    "/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|webp)$).*)",
  ],
};
