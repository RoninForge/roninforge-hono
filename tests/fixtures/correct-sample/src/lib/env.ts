import type { DrizzleD1Database } from 'drizzle-orm/d1'
import type * as schema from '../db/schema'

export type Bindings = {
  DB: D1Database
  ASSETS: Fetcher
  ENV: string
}

export type Variables = {
  db: DrizzleD1Database<typeof schema>
  requestId: string
}

export type AppEnv = { Bindings: Bindings; Variables: Variables }

// Re-exported for the default-export `satisfies ExportedHandler<Bindings>` annotation
// in src/index.ts. Kept here so consumers import a single type alias.
