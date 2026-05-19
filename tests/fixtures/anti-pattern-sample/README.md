# anti-pattern-sample fixture

**This is intentionally BAD code.** Every file violates one or more anti-patterns documented in `rules/hono-anti-patterns.mdc`. It exists so the plugin's validation script can verify that:

1. The reviewer agent catches the violations
2. The `correct-sample` fixture is the inverse (no banned patterns appear)

`package.json` pins `hono ^3.12.0` on purpose - the v3 era is the LLM training-data baseline for most pre-2025 models.

## Tracked violations

Numbers reference local entry numbers in `rules/hono-anti-patterns.mdc` (1-59).

| File | Entry | Description |
|---|---|---|
| `src/index.ts` | 1 | missing return on c.json |
| `src/index.ts` | 2 | (req, res) Express handler shape |
| `src/index.ts` | 3 | `(req, res, next)` middleware signature |
| `src/index.ts` | 4 | `(err, req, res, next)` error middleware |
| `src/index.ts` | 6 | npm cors import |
| `src/index.ts` | 13 | c.jsonT() |
| `src/index.ts` | 15 | addEventListener('fetch') + app.handleEvent |
| `src/index.ts` | 16 | c.req.cookie() |
| `src/index.ts` | 17 | c.env() function call |
| `src/index.ts` | 20 | hono/middleware barrel |
| `src/index.ts` | 23 | app.head() |
| `src/index.ts` | 24 | new Hono() without Bindings/Variables |
| `src/index.ts` | 29 | c.notFound() in RPC route |
| `src/index.ts` | 34 | process.env in Workers |
| `src/index.ts` | 37 | serveStatic from hono/cloudflare-workers |
| `src/index.ts` | 40 | missing await on D1 .run() |
| `src/index.ts` | 43 | cors origin '*' with credentials |
| `src/index.ts` | 48 | hard-coded JWT secret |
| `src/index.ts` | 50 | sub-app notFound (dead code) |
| `src/index.ts` | 53 | basePath as statement |
| `src/index.ts` | 55 | export default app (Workers needs { fetch }) |
| `src/cookie-helper.ts` | 45 | cookie without httpOnly/secure/sameSite/path |
| `src/cookie-helper.ts` | 46 | sameSite:'None' without secure:true |
| `src/test.ts` | 12 | supertest |
| `wrangler.toml` | 36 | node_compat flag instead of nodejs_compat |
| `wrangler.toml` | (style) | wrangler.toml on a fixture that targets 2026 (use wrangler.jsonc) |
| `package.json` | (deprecated) | @hono/sentry (Sentry deprecated it) |
| `package.json` | (deprecated) | lucia (deprecated March 2025) |
