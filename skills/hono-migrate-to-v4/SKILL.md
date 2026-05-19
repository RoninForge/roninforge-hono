---
name: hono-migrate-to-v4
description: "Stage-by-stage migration from Hono v3 to v4: bump hono pin to ^4.12.19 (mandatory >= 4.9.7 for CVE-2025-59139), replace c.jsonT() with c.json() (always returns TypedResponse), replace c.stream/c.streamText Context methods with stream/streamText/streamSSE from hono/streaming, replace c.req.cookie/c.cookie with getCookie/setCookie from hono/cookie, replace c.env() function call with c.env property + getRuntimeKey() from hono/adapter for runtime detection, replace app.showRoutes()/app.routerName with showRoutes/getRouterName from hono/dev, replace addEventListener('fetch') Service Worker entry with export default { fetch: app.fetch }, drop the hono/middleware barrel import for per-middleware subpath imports, replace c.req.headers()/body()/signal() accessor methods with c.req.raw.headers/.body/.signal, replace LambdaFunctionUrlRequestContext with ApiGatewayRequestContextV2, replace hono/nextjs with hono/vercel, drop app.head() routes (HEAD auto-derived from GET), update FC to require explicit PropsWithChildren<P>, replace validator-returns-response pattern with validator-throws-HTTPException + register app.onError, replace c.req as raw Request access with c.req.raw, Deno-only: switch import from deno.land/x to jsr:@hono/hono, @hono/node-server v2 requires Node 20+ and drops the /vercel adapter. Companion to hono-anti-patterns rule entries 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23."
---

# Migrate from Hono v3 to v4

## When to use

Use when:

- The project is pinned to `hono ^3.x` and needs to move to `^4.x`
- A reviewer flagged `c.jsonT`, `c.stream`, `c.env()`, `c.req.cookie`, `app.showRoutes`, or the `hono/middleware` barrel
- You see a build error that traces back to a v4 removed API

Target end state: `hono ^4.12.19` (mandatory `>= 4.9.7` for CVE-2025-59139). The companion `hono-anti-patterns` rule rejects each removed API by name (entries 13-23).

## Reference

Hono's official migration guide: https://github.com/honojs/hono/blob/main/docs/MIGRATION.md

## Stage-by-stage

### Stage 0: pin + sanity check

```bash
# Check current version
npm ls hono

# Read the full migration guide once
cat node_modules/hono/docs/MIGRATION.md
```

### Stage 1: bump pins and reinstall

```json
{
  "dependencies": {
    "hono": "^4.12.19"
  },
  "devDependencies": {
    "@hono/node-server": "^2.0.3",
    "@hono/zod-validator": "^0.8.0"
  }
}
```

If on Node: `@hono/node-server >= 2.0.0` requires **Node 20+** AND removed the bundled `/vercel` adapter. Bump Node first if needed.

```bash
pnpm install
pnpm tsc --noEmit
```

The TypeScript errors that surface next ARE the v4 migration list.

### Stage 2: response builders

```ts
// BEFORE (v3)
return c.jsonT({ ok: true })

// AFTER (v4)
return c.json({ ok: true })   // c.json now ALWAYS returns TypedResponse
```

`c.text()` also gained `TypedResponse` since v4.3.0 - RPC clients can discriminate text payloads.

### Stage 3: streaming

```ts
// BEFORE (v3 - Context methods)
return c.streamText(async (stream) => { await stream.write('hi') })

// AFTER (v4 - helper imports)
import { streamText, stream, streamSSE } from 'hono/streaming'

app.get('/', (c) => streamText(c, async (s) => { await s.write('hi') }))
app.get('/sse', (c) => streamSSE(c, async (s) => { await s.writeSSE({ data: 'tick' }) }))
```

### Stage 4: cookies

```ts
// BEFORE (v3)
const v = c.req.cookie('session')
c.cookie('session', token, { httpOnly: true })

// AFTER (v4 - hono/cookie helpers)
import { getCookie, setCookie, deleteCookie } from 'hono/cookie'

const v = getCookie(c, 'session')
setCookie(c, 'session', token, {
  httpOnly: true,
  secure: true,
  sameSite: 'Lax',
  path: '/',
})
deleteCookie(c, 'session', { path: '/' })
```

### Stage 5: `c.env` and runtime detection

```ts
// BEFORE (v3)
const runtime = c.env()           // function form returned runtime adapter

// AFTER (v4)
import { getRuntimeKey } from 'hono/adapter'
const runtime = getRuntimeKey()   // 'workers' | 'bun' | 'deno' | 'node' | ...

// c.env is now ONLY an object of bindings:
const dbBinding = c.env.DB
```

### Stage 6: dev helpers

```ts
// BEFORE (v3)
app.showRoutes()
console.log(app.routerName)

// AFTER (v4)
import { showRoutes, getRouterName } from 'hono/dev'
showRoutes(app, { verbose: true })
console.log(getRouterName(app))
```

### Stage 7: Workers entry point

```ts
// BEFORE (v3 - Service Worker syntax)
addEventListener('fetch', (event) => app.handleEvent(event))

// AFTER (v4 - ES Module)
export default {
  fetch: app.fetch,
}
```

If you also want `scheduled` / `queue` / `email` handlers:

```ts
export default {
  fetch: app.fetch,
  scheduled: async (event, env, ctx) => { /* ... */ },
  queue: async (batch, env, ctx) => { /* ... */ },
  email: async (message, env, ctx) => { /* ... */ },
} satisfies ExportedHandler<Env>
```

### Stage 8: middleware imports

```ts
// BEFORE (v3 - barrel import)
import { logger, cors, bearerAuth } from 'hono/middleware'

// AFTER (v4 - per-middleware subpath)
import { logger } from 'hono/logger'
import { cors } from 'hono/cors'
import { bearerAuth } from 'hono/bearer-auth'
```

### Stage 9: `HonoRequest` accessor methods

```ts
// BEFORE (v3 - method form)
c.req.headers()
c.req.body()
c.req.signal()
c.req.referrer()
c.req.keepalive()
c.req.integrity()

// AFTER (v4 - property form on raw Request)
c.req.raw.headers
c.req.raw.body
c.req.raw.signal
c.req.raw.referrer
c.req.raw.keepalive
c.req.raw.integrity
```

### Stage 10: AWS Lambda

```ts
// BEFORE (v3)
import { LambdaFunctionUrlRequestContext } from 'hono/aws-lambda'

// AFTER (v4 - consolidated)
import { ApiGatewayRequestContextV2 } from 'hono/aws-lambda'
```

### Stage 11: Next.js adapter

```ts
// BEFORE (v3)
import { handle } from 'hono/nextjs'

// AFTER (v4 - hono/vercel covers it)
import { handle } from 'hono/vercel'
```

### Stage 12: `app.head` removed

```ts
// BEFORE (v3)
app.head('/health', (c) => c.body(null, 200))

// AFTER (v4 - HEAD is auto-derived from GET)
app.get('/health', (c) => c.text('ok'))
```

### Stage 13: JSX `FC` no longer includes children

```ts
// BEFORE (v3)
import type { FC } from 'hono/jsx'
const Layout: FC = (props) => <html><body>{props.children}</body></html>

// AFTER (v4)
import type { PropsWithChildren } from 'hono/jsx'
const Layout = ({ children }: PropsWithChildren) => (
  <html><body>{children}</body></html>
)
```

### Stage 14: validator throws now

```ts
// v4 - validators THROW HTTPException(400) on failure
// (v3 returned a response directly)

// You MUST register app.onError to handle the throw:
import { HTTPException } from 'hono/http-exception'

app.onError((err, c) => {
  if (err instanceof HTTPException) return err.getResponse()
  console.error(err)
  return c.json({ error: 'internal' }, 500)
})
```

To customize the validator's error response:

```ts
app.post('/users',
  zValidator('json', schema, (result, c) => {
    if (!result.success) {
      return c.json({
        error: 'validation_failed',
        issues: result.error.issues,
      }, 422)
    }
  }),
  handler
)
```

### Stage 15: Deno - switch to JSR

```ts
// BEFORE (v3 / v4 < 4.4.0)
import { Hono } from 'https://deno.land/x/hono/mod.ts'

// AFTER (v4.4.0+)
import { Hono } from 'jsr:@hono/hono'
```

`deno.land/x/hono` is no longer updated. JSR (`jsr:@hono/hono`) is the supported channel.

### Stage 16: `@hono/node-server` v2 (Node only)

If on Node:

```ts
// BEFORE (v1)
import { serve } from '@hono/node-server'
serve(app)

// AFTER (v2)
import { serve } from '@hono/node-server'
serve({ fetch: app.fetch, port: 3000 })
```

v2 breaking changes:
- Drops Node 18 support (requires Node 20+)
- Removes the bundled `@hono/node-server/vercel` adapter (use `getRequestListener` to recreate it manually)
- Up to ~2.3x throughput improvement
- First-class WebSocket via `@hono/node-ws`

## Stage 17: `serveStatic` deprecation (Workers only)

```ts
// BEFORE (v3 / v4 < 4.3.0)
import { serveStatic } from 'hono/cloudflare-workers'
import manifest from '__STATIC_CONTENT_MANIFEST'
app.use('/static/*', serveStatic({ root: './', manifest }))

// AFTER - Workers Static Assets binding
// wrangler.jsonc:
//   "assets": { "directory": "./public", "binding": "ASSETS" }

type Bindings = { ASSETS: Fetcher }
const app = new Hono<{ Bindings: Bindings }>()
app.get('/static/*', (c) => c.env.ASSETS.fetch(c.req.raw))
```

## Stage 18: `app.fire()` deprecated (v4.8.0+)

If using the Service Worker adapter:

```ts
// DEPRECATED since v4.8.0
app.fire()

// CORRECT
import { fire } from 'hono/service-worker'
fire(app)
```

## Stage 19: rerun tests

```bash
pnpm test
```

If you were on `supertest`, switch to `app.request()` or `testClient(app)`:

```ts
// BEFORE
import request from 'supertest'
request(app).get('/').expect(200)

// AFTER
import { testClient } from 'hono/testing'
const client = testClient(app)
const res = await client.users.$get()
```

## Stage 20: verify security pins

After migration, ensure:

- `hono >= 4.9.7` (CVE-2025-59139 / GHSA-92vj-g62v-jqhh - bodyLimit bypass)
- `hono >= 4.12.18` if rendering JSX SSR (tag / attribute / CSS injection hardening)
- `@hono/sentry` replaced by `@sentry/hono` (community middleware deprecated by Sentry)

## Workflow summary

```bash
# 1. Bump pins
pnpm add hono@^4.12.19 @hono/node-server@^2.0.3 @hono/zod-validator@^0.8.0

# 2. Type-check; the errors are the migration list
pnpm tsc --noEmit

# 3. Address removed APIs (stages 2-18 above)

# 4. Add app.onError to handle validator throws
# 5. Switch Deno imports to jsr:@hono/hono
# 6. Replace supertest with app.request / testClient

# 7. Run tests
pnpm test

# 8. Smoke test the dev server
pnpm dev
```

## Common mistakes during migration

- Forgetting to bump Node to 20+ when upgrading `@hono/node-server` to v2
- Leaving `c.jsonT(...)` calls (TypeScript catches sync; async variant compiles but throws)
- Mixing `hono/middleware` barrel with per-middleware subpath imports (deduplicate)
- Skipping `app.onError` after validators started throwing
- Forgetting to bump `compatibility_date` past 2024-09-23 when switching to `nodejs_compat`

## What this skill does NOT do

- Migrate from Express to Hono - that is a rewrite, not a migration. The `hono-routing-and-rpc` rule covers the Express -> Hono mapping table.
- Migrate from Fastify to Hono.
- Migrate from Hono v2 to v4 - run the v2 -> v3 stage first using Hono's migration doc.
