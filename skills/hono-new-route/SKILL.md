---
name: hono-new-route
description: "Scaffold a Hono v4 route with chained-route inference for RPC, zValidator placed as a route argument (NOT app.use), c.req.valid('json') typed access, c.req.param() typed from path, c.json() with discriminated-union returns for typed errors over RPC (NOT c.notFound, NOT new Response), c.json(..., 200) for typed status codes, optional Bindings + Variables generics on the Hono instance. Refuses Rails-style controllers (loses path-param inference per Hono Best Practices), zValidator before the handler instead of as a route arg, c.notFound() in RPC-consumed routes, raw new Response() in RPC routes. Pairs with hono-core, hono-routing-and-rpc, hono-validators, hono-anti-patterns rules."
---

# Scaffold a New Hono v4 Route

## When to use

Use when:

- Adding a new endpoint to a Hono app or sub-app
- Converting an Express route to Hono
- A reviewer flagged a route losing RPC type inference because it was defined as a statement instead of chained

Target: `hono ^4.12.19`, `@hono/zod-validator ^0.8.0`. The companion `hono-core`, `hono-routing-and-rpc`, `hono-validators`, and `hono-anti-patterns` rules cover the surrounding patterns.

## Output: a single chained sub-app

For a feature `/users`, the scaffold writes `src/routes/users.ts` and wires it into `src/index.ts`.

### `src/routes/users.ts`

```ts
import { Hono } from 'hono'
import { zValidator } from '@hono/zod-validator'
import { z } from 'zod'
import { HTTPException } from 'hono/http-exception'

type Bindings = { DB: D1Database }
type Variables = { userId: string }

const createUserSchema = z.object({
  name: z.string().min(1),
  email: z.string().email(),
})

const idParamSchema = z.object({
  id: z.string().uuid(),
})

const users = new Hono<{ Bindings: Bindings; Variables: Variables }>()
  .get('/', async (c) => {
    const rows = await c.env.DB.prepare('SELECT id, name, email FROM users').all()
    return c.json({ users: rows.results } as const)
  })
  .get('/:id', zValidator('param', idParamSchema), async (c) => {
    const { id } = c.req.valid('param')
    const row = await c.env.DB.prepare('SELECT id, name, email FROM users WHERE id = ?')
      .bind(id)
      .first()
    if (!row) return c.json({ error: 'not_found' as const }, 404)
    return c.json({ user: row } as const, 200)
  })
  .post('/', zValidator('json', createUserSchema), async (c) => {
    const body = c.req.valid('json')
    const id = crypto.randomUUID()
    await c.env.DB.prepare('INSERT INTO users (id, name, email) VALUES (?, ?, ?)')
      .bind(id, body.name, body.email)
      .run()
    return c.json({ user: { id, ...body } } as const, 201)
  })
  .delete('/:id', zValidator('param', idParamSchema), async (c) => {
    const { id } = c.req.valid('param')
    const result = await c.env.DB.prepare('DELETE FROM users WHERE id = ?').bind(id).run()
    if (result.meta.changes === 0) {
      return c.json({ error: 'not_found' as const }, 404)
    }
    return c.body(null, 204)
  })

export default users
export type UsersApp = typeof users
```

### Wiring it into `src/index.ts`

```ts
import { Hono } from 'hono'
import { logger } from 'hono/logger'
import { secureHeaders } from 'hono/secure-headers'
import { HTTPException } from 'hono/http-exception'
import users from './routes/users'

const app = new Hono<{ Bindings: Env }>()
  .use('*', logger())
  .use('*', secureHeaders())
  .route('/users', users)
  .notFound((c) => c.json({ error: 'not_found' }, 404))
  .onError((err, c) => {
    if (err instanceof HTTPException) return err.getResponse()
    console.error(err)
    return c.json({ error: 'internal' }, 500)
  })

export type AppType = typeof app
export default { fetch: app.fetch } satisfies ExportedHandler<Env>
```

## Rules baked into the scaffold

1. **Routes are chained.** Every `.get` / `.post` / `.put` / `.delete` returns a new Hono with the route added to its type. Statement form throws the type away. (anti-pattern 25)
2. **Sub-apps mounted with chained `.route`.** Same rule. (anti-pattern 26)
3. **`zValidator` placed as a ROUTE argument, not `app.use`.** Validators contribute to the per-route type; global registration breaks `c.req.valid()`. (anti-pattern 28)
4. **`c.req.valid('json' | 'param' | 'query')` for typed body / params / query.** Never destructure `await c.req.json()` and then validate by hand.
5. **`c.json({ ... } as const, status)` for typed errors over RPC.** Never `c.notFound()` in RPC-consumed routes. (anti-pattern 29)
6. **Never return raw `new Response(...)` from RPC-consumed routes.** Use `c.json()` to keep client types. (anti-pattern 30)
7. **`Bindings` and `Variables` generics declared.** Without them `c.env` is `{}` and `c.get`/`c.set` are unchecked. (anti-pattern 24)
8. **Sub-app `notFound` NOT defined.** Only top-level `notFound` fires. (anti-pattern 50)
9. **`app.onError` registered to catch `HTTPException` from validators.** v4 validators throw on invalid input.
10. **D1 statements always awaited.** `.run()` / `.first()` / `.all()` return Promises. (anti-pattern 40)

## Workflow

1. **Choose the feature path.** `/users`, `/posts`, etc. Put the sub-app at `src/routes/<feature>.ts`.
2. **Declare schemas first.** Zod schemas at the top of the file.
3. **Chain every route.** Each `.get` / `.post` returns the Hono with the new route in its type. Export `typeof users`.
4. **Mount in `src/index.ts`.** `app.route('/users', users)`, chained.
5. **Register `app.notFound` and `app.onError` at the top level.**

## Variations

### Multi-validator route

```ts
.post('/:id/comments',
  zValidator('param', z.object({ id: z.string().uuid() })),
  zValidator('json', commentSchema),
  zValidator('header', z.object({ 'x-request-id': z.string().optional() })),
  async (c) => {
    const { id } = c.req.valid('param')
    const body = c.req.valid('json')
    const headers = c.req.valid('header')
    return c.json({ id, body, headers } as const, 201)
  }
)
```

### Custom validator error response

```ts
.post('/',
  zValidator('json', createUserSchema, (result, c) => {
    if (!result.success) {
      return c.json({
        error: 'validation_failed' as const,
        issues: result.error.issues,
      }, 422)
    }
  }),
  handler
)
```

### Sub-app with its own middleware

```ts
const users = new Hono<{ Bindings: Bindings }>()
  .use('*', async (c, next) => {
    const auth = c.req.header('authorization')
    if (!auth) throw new HTTPException(401, { message: 'Unauthorized' })
    await next()
  })
  .get('/', listHandler)
  .get('/:id', getHandler)
```

### Background work with `waitUntil` (Workers only)

```ts
.post('/event', async (c) => {
  const body = await c.req.json()
  c.executionCtx.waitUntil(sendAnalytics(body))
  return c.json({ ok: true } as const, 202)
})
```

For runtime portability, wrap `c.executionCtx.waitUntil` in try/catch (anti-pattern 39).

## Common mistakes the scaffold refuses

- `app.get('/users', getUsers)` followed by `app.post('/users', createUser)` as separate statements (loses RPC types).
- `app.use('/users', zValidator('json', schema))` (TS error on `c.req.valid('json')`).
- `if (!user) return c.notFound()` in a route the RPC client consumes (anti-pattern 29).
- `return new Response(JSON.stringify(...))` in RPC routes (client sees `unknown`).
- Sub-app `users.notFound(...)` calls (silently dead code).
- `c.env.DB.prepare(...).run()` without `await` (insert may be cancelled when worker terminates).

## What this skill does NOT scaffold

- The Workers project itself. See `/hono-cloudflare-workers-setup`.
- The RPC client. See `/hono-rpc-setup`.
- A migration from v3. See `/hono-migrate-to-v4`.
- Tests. See the `hono-testing` rule.
