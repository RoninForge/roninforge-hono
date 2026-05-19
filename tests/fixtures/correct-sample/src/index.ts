import { Hono } from 'hono'
import { logger } from 'hono/logger'
import { secureHeaders } from 'hono/secure-headers'
import { cors } from 'hono/cors'
import { csrf } from 'hono/csrf'
import { bodyLimit } from 'hono/body-limit'
import { requestId } from 'hono/request-id'
import { HTTPException } from 'hono/http-exception'
import { setCookie, deleteCookie } from 'hono/cookie'
import { zValidator } from '@hono/zod-validator'
import { z } from 'zod'
import { dbMiddleware } from './middleware/db'
import users from './routes/users'
import type { AppEnv, Bindings } from './lib/env'

const TEN_MB = 10 * 1024 * 1024

const signInSchema = z.object({ token: z.string().min(1) })

const app = new Hono<AppEnv>()
  .use('*', logger())
  .use('*', requestId())
  .use('*', secureHeaders())
  .use('/api/*', cors({
    origin: ['https://example.com'],
    credentials: true,
  }))
  .use('/api/*', csrf({ origin: 'https://example.com' }))
  .use('*', dbMiddleware)

  .get('/', (c) => c.json({ ok: true } as const, 200))

  .post('/sign-in', bodyLimit({ maxSize: TEN_MB }), zValidator('json', signInSchema), (c) => {
    const { token } = c.req.valid('json')
    setCookie(c, 'session', token, {
      httpOnly: true,
      secure: true,
      sameSite: 'Lax',
      path: '/',
      maxAge: 60 * 60 * 24 * 7,
    })
    return c.json({ ok: true } as const, 200)
  })

  .post('/sign-out', (c) => {
    deleteCookie(c, 'session', { path: '/' })
    return c.json({ ok: true } as const, 200)
  })

  .get('/static/*', (c) => c.env.ASSETS.fetch(c.req.raw))

  .route('/api/users', users)

  .notFound((c) => c.json({ error: 'not_found' as const }, 404))
  .onError((err, c) => {
    if (err instanceof HTTPException) return err.getResponse()
    console.error(err)
    return c.json({ error: 'internal' as const }, 500)
  })

export type AppType = typeof app

export default {
  fetch: app.fetch,
} satisfies ExportedHandler<Bindings>
