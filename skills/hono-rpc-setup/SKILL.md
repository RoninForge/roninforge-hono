---
name: hono-rpc-setup
description: "Scaffold the Hono v4 RPC client (hc<typeof app>) wired against a typed server app. Critical setup: export type AppType = typeof app from the server (NOT export default app), import type { AppType } on the client (NEVER value-import; that drags server bundle into the browser - the #1 RPC bundle-bloat pitfall), absolute URL passed to hc() (relative URLs throw at runtime), InferRequestType / InferResponseType for TanStack Query / SWR integration, parseResponse client utility for typed error throws, $path() method for typed URL construction, $url() requires absolute base URL. Refuses: relative-URL hc('/'), value-import of the server app, c.notFound() in RPC routes (cannot type), raw new Response() in RPC routes (cannot type), unchained server routes (drops the type). Pairs with hono-routing-and-rpc, hono-core, hono-anti-patterns rules."
---

# Scaffold the Hono v4 RPC Client

## When to use

Use when:

- Setting up the typed `hc<AppType>` client for the first time
- Debugging "where did my types go" on the RPC client (you imported the server module as a value instead of `import type`)
- Wiring `hc` into TanStack Query / SWR
- A reviewer flagged a relative-URL `hc('/')` call

Target: `hono ^4.12.19`. The companion `hono-routing-and-rpc`, `hono-core`, and `hono-anti-patterns` rules cover the surrounding patterns.

## The two-file pattern (load-bearing)

### Server: `src/server/app.ts`

Chain every route. Export `typeof app` AND the running app.

```ts
import { Hono } from 'hono'
import { zValidator } from '@hono/zod-validator'
import { z } from 'zod'

const createUserSchema = z.object({ name: z.string().min(1) })

const app = new Hono()
  .get('/users', (c) => c.json([{ id: '1', name: 'Jane' }] as const))
  .post('/users', zValidator('json', createUserSchema), (c) => {
    const body = c.req.valid('json')
    return c.json({ id: '2', ...body } as const, 201)
  })
  .get('/users/:id', (c) => {
    const id = c.req.param('id')
    return c.json({ id, name: 'Jane' } as const)
  })

export type AppType = typeof app
export default app
```

### Client: `src/client/api.ts`

`import type` is LOAD-BEARING. Value-import drags `drizzle-orm`, `node:crypto`, `fs`, native deps into the browser bundle.

```ts
import type { AppType } from '../server/app'   // TYPE-ONLY import
import { hc } from 'hono/client'

const baseUrl =
  typeof window !== 'undefined' ? window.location.origin : 'https://api.example.com'

export const api = hc<AppType>(baseUrl)
```

### Calling the API

```ts
import { api } from './client/api'

// GET /users
const usersRes = await api.users.$get()
if (usersRes.ok) {
  const users = await usersRes.json()   // typed [{ id, name }]
}

// POST /users { name }
const createRes = await api.users.$post({ json: { name: 'Jane' } })
if (createRes.status === 201) {
  const created = await createRes.json()
}

// GET /users/:id
const userRes = await api.users[':id'].$get({ param: { id: '1' } })
const user = await userRes.json()
```

## Rules baked into the scaffold

1. **Server routes are chained.** `typeof app` only carries route types if every `.get` / `.post` / `.route` is chained. (anti-pattern 25)
2. **Server exports `export type AppType = typeof app`.** Type alias is the channel into the client.
3. **Client imports `import type { AppType }`.** Value-import breaks bundles. (anti-pattern 32)
4. **`hc<AppType>(absoluteUrl)`.** Relative URLs make `$url()` throw at runtime. (anti-pattern 31)
5. **Server uses `c.json(...)` for all RPC-consumed responses.** Raw `new Response()` breaks RPC types. (anti-pattern 30)
6. **`c.json({ error } as const, status)` for typed errors.** Never `c.notFound()` in RPC routes. (anti-pattern 29)

## TanStack Query integration

```ts
import { useQuery, useMutation } from '@tanstack/react-query'
import type { InferRequestType, InferResponseType } from 'hono/client'
import { api } from './api'

type CreateUserReq = InferRequestType<typeof api.users.$post>['json']
type UsersRes = InferResponseType<typeof api.users.$get>

function useUsers() {
  return useQuery<UsersRes>({
    queryKey: ['users'],
    queryFn: async () => {
      const res = await api.users.$get()
      if (!res.ok) throw new Error('Failed to load users')
      return res.json()
    },
  })
}

function useCreateUser() {
  return useMutation({
    mutationFn: async (input: CreateUserReq) => {
      const res = await api.users.$post({ json: input })
      if (!res.ok) throw new Error('Failed to create user')
      return res.json()
    },
  })
}
```

For thinner setup, community helpers exist: `hono-rpc-query` (auto-generates `queryOptions`/`mutationOptions` per endpoint), `hono-rpc-swr` (SWR shape).

## `parseResponse` for typed error throws (v4.9.0+)

```ts
import { parseResponse } from 'hono/client'

try {
  const data = await parseResponse(api.users.$get())
  // typed success body
} catch (err) {
  // structured error with status and parsed body
}
```

## `$path()` method (v4.12.0+)

Get the URL path string without making the request - useful for cache keys, programmatic navigation:

```ts
const path = api.users[':id'].$path({ id: '123' })
// '/users/123'
```

## Typed base URL (v4.11.0+)

```ts
const api = hc<AppType, 'https://api.example.com'>('https://api.example.com')
// $url() now infers the absolute URL
```

## Workflow

1. **Server side:** make sure the app is chained end to end. `export type AppType = typeof app`.
2. **Client side:** create a single `api.ts` module with `import type { AppType }` and the configured `hc<AppType>(url)`.
3. **Consumers** import `api` from that module. Never `import { hc } from 'hono/client'` everywhere.
4. **If you see `unknown` on `.json()`:** check (a) the server route was chained, (b) the client used `import type`.

## When the IDE slows down (30+ routes)

Reports of 8-minute CI builds and unusable autocomplete at large route graphs. Mitigations in order of impact:

1. **TypeScript project references.** Move the server into its own tsconfig project so `tsc` materializes types into `.d.ts` once and `tsserver` reads cached output. Canonical write-up: [Catalin Pit: Hono RPC and TypeScript Project References](https://catalins.tech/hono-rpc-in-monorepos/).
2. **Split into multiple sub-apps.** `hc<UsersApp>` and `hc<PostsApp>` separately instead of one `hc<RootApp>`.
3. **Specify type arguments manually** when chaining many `.get` / `.post`.

## Common mistakes the scaffold refuses

- `hc<AppType>('/')` - relative URL throws on `$url()`.
- `import { type AppType, default as app } from '../server/app'` - value-import drags server modules into client.
- Server routes defined as statements instead of chained.
- Server using `c.notFound()` or `new Response()` in RPC-consumed routes.
- Calling `hc()` per component instead of exporting a single `api` module.

## What this skill does NOT scaffold

- A new route. See `/hono-new-route`.
- A Workers project. See `/hono-cloudflare-workers-setup`.
- TanStack Query / SWR setup itself - just the typed bindings into Hono RPC.
