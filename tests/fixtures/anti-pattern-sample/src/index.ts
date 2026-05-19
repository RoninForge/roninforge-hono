// INTENTIONALLY BAD - DO NOT COPY
// Every line here violates at least one anti-pattern from rules/hono-anti-patterns.mdc.
// Numbers in comments reference the rule file's local entry numbers (1-59).

import { Hono } from 'hono'
import { serveStatic } from 'hono/cloudflare-workers'   // anti-pattern 37: deprecated since v4.3.0
import { logger, cors, jwt } from 'hono/middleware'      // anti-pattern 20: barrel import removed in v4
import cors2 from 'cors'                                  // anti-pattern 6: npm cors (Express middleware)

const app = new Hono()   // anti-pattern 24: no Bindings/Variables generics

// Express-style middleware signature
app.use((req, res, next) => {   // anti-pattern 3
  console.log(req.url)
  next()
})

// Express-style error middleware
app.use((err, req, res, next) => {   // anti-pattern 4
  res.status(500).json({ error: err.message })
})

// CORS misconfiguration
app.use(cors({ origin: '*', credentials: true }))   // anti-pattern 43: wildcard + credentials silently dropped

// Body parser (Hono parses on demand)
app.use(cors2())                                     // anti-pattern 6

// Hard-coded JWT secret
app.use('/api/*', jwt({ secret: 'supersecret' }))   // anti-pattern 48

// v3-era APIs (removed in v4)
app.get('/v3-api', (c) => {
  const session = c.req.cookie('session')           // anti-pattern 16: removed in v4
  const runtime = c.env()                           // anti-pattern 17: removed in v4
  return c.jsonT({ session, runtime })              // anti-pattern 13: removed in v4
})

// Missing return - resolves to undefined
app.get('/missing-return', (c) => {                 // anti-pattern 1
  c.json({ ok: true })
})

// process.env in Workers code
app.get('/secret', (c) => {                         // anti-pattern 34
  return c.json({ key: process.env.JWT_SECRET })
})

// c.notFound in RPC-consumed route
app.get('/user/:id', async (c) => {
  const user = null
  if (!user) return c.notFound()                    // anti-pattern 29
  return c.json(user)
})

// Express-style res.json
app.get('/express', (req, res) => {                 // anti-pattern 2
  res.json({ ok: true })
})

// Missing await on D1
app.post('/d1', async (c) => {
  c.env.DB.prepare('INSERT INTO x VALUES (?)').bind('a').run()   // anti-pattern 40
  return c.json({ ok: true })
})

// Sub-app with dead notFound
const users = new Hono()
users.notFound((c) => c.json({ error: 'dead code' }, 404))      // anti-pattern 50
app.route('/users', users)

// basePath as statement - prefix is thrown away
const api = new Hono()
api.basePath('/api')                                              // anti-pattern 53
api.get('/x', (c) => c.json({}))

// Deprecated serveStatic
app.use('/static/*', serveStatic({ root: './' }))                // anti-pattern 37

// app.head removed in v4
app.head('/health', (c) => c.body(null, 200))                    // anti-pattern 23

// Old Service Worker entry
addEventListener('fetch', (event) => app.handleEvent(event))     // anti-pattern 15: removed in v4

// Wrong Workers export shape
export default app                                                // anti-pattern 55: needs { fetch: app.fetch }
