# correct-sample fixture

Gold-standard Hono v4 on Cloudflare Workers with D1 + Drizzle.

## What it demonstrates

- `Bindings` and `Variables` generics on `new Hono<AppEnv>()` (no `c.env` as `any`)
- `wrangler.jsonc` (Cloudflare's 2026 canonical shape) with `compatibility_date >= 2024-09-23` and `compatibility_flags: ["nodejs_compat"]`
- Routes chained end to end - `typeof app` carries the full schema for RPC
- Sub-app (`src/routes/users.ts`) mounted with `.route('/api/users', users)`, chained
- `zValidator` as a ROUTE argument (never `app.use`)
- `c.req.valid('json' | 'param')` for typed body / params
- `c.json({ ... } as const, status)` for typed RPC responses, including typed 404
- `secureHeaders` + `cors` (explicit origin allow-list, NOT `*` + credentials) + `csrf` + `bodyLimit` registered
- Cookies always `{ httpOnly, secure, sameSite, path, maxAge }`
- `app.onError` registered to catch `HTTPException` from validators
- `app.notFound` at the top level (no sub-app `notFound` dead code)
- D1 writes via Drizzle, awaited
- `createMiddleware<Env>` from `hono/factory` for the db injection middleware
- Static assets via the `ASSETS` binding (NOT deprecated `serveStatic`)
- `export default { fetch: app.fetch } satisfies ExportedHandler<Bindings>`

## Pin floors

- `hono ^4.12.19` (mandatory `>= 4.9.7` for CVE-2025-59139)
- `@hono/zod-validator ^0.8.0`
- `zod ^4.0.0`
- `drizzle-orm` latest
- `@cloudflare/vitest-pool-workers ^0.7.0` for real-runtime tests
- Wrangler `^4.0.0`
