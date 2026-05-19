import { Hono } from 'hono'
import { zValidator } from '@hono/zod-validator'
import { z } from 'zod'
import { eq } from 'drizzle-orm'
import type { AppEnv } from '../lib/env'
import { users as usersTable } from '../db/schema'

const createUserSchema = z.object({
  name: z.string().min(1),
  email: z.string().email(),
})

const idParamSchema = z.object({
  id: z.string().uuid(),
})

const users = new Hono<AppEnv>()
  .get('/', async (c) => {
    const rows = await c.var.db.select().from(usersTable).all()
    return c.json({ users: rows } as const, 200)
  })
  .get('/:id', zValidator('param', idParamSchema), async (c) => {
    const { id } = c.req.valid('param')
    const row = await c.var.db.select().from(usersTable).where(eq(usersTable.id, id)).get()
    if (!row) return c.json({ error: 'not_found' as const }, 404)
    return c.json({ user: row } as const, 200)
  })
  .post('/', zValidator('json', createUserSchema), async (c) => {
    const body = c.req.valid('json')
    const id = crypto.randomUUID()
    await c.var.db.insert(usersTable).values({ id, ...body }).run()
    return c.json({ user: { id, ...body } } as const, 201)
  })

export default users
export type UsersApp = typeof users
