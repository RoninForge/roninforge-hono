---
name: hono-validate
description: "Run the plugin's validate-plugin.sh, then tsc --noEmit, then app-level tests, then a grep audit for syntactic anti-patterns the type checker won't catch (c.jsonT, c.stream as Context method, c.req.cookie, c.env() function call, app.showRoutes, app.handleEvent, app.fire(), hono/nextjs, hono/middleware barrel, serveStatic from hono/cloudflare-workers, deno.land/x/hono, supertest, process.env in Workers, node_compat flag, hard-coded JWT secret, c.notFound() in RPC routes, raw new Response in RPC routes, missing await on D1 .run/.first/.all, missing return on c.json calls, sameSite:'None' without secure:true, cors origin:'*' with credentials:true, missing bodyLimit on POST routes, missing import type on hc imports). Refuses to ship if any error fires. Pairs with all hono rules."
---

# Validate a Hono Plugin / App

## When to use

Use when:

- You finished a Hono feature and want to verify it before opening a PR
- A reviewer asked you to run the validation suite
- You suspect a v3-era API leaked back in (LLM-generated code)

Pairs with every `hono-*` rule. Refuses to ship if anything fires.

## Workflow

### 1. Run the plugin's validation script

```bash
./tests/validation/validate-plugin.sh
```

Must exit `0`. The script checks:

- `.cursor-plugin/plugin.json` is valid JSON with `name`, `version`, `description`, `author`, `license`
- Each `rules/*.mdc` has YAML frontmatter with `description`, `globs` (or `alwaysApply: true`)
- Each `skills/*/SKILL.md` has YAML frontmatter with `name` (matching directory) and `description`
- Each `agents/*.md` has YAML frontmatter with `name` and `description`
- `README.md`, `LICENSE`, `CHANGELOG.md` exist
- No em dashes (U+2014) in any rule / skill / agent / README / CHANGELOG
- No emojis in any rule / skill / agent / README / CHANGELOG
- No "Hono v5" references anywhere (no v5 exists)
- `correct-sample` fixture has zero banned-pattern violations
- `anti-pattern-sample` fixture has >= 8 tracked violations

### 2. TypeScript check

```bash
pnpm tsc --noEmit
```

Must exit `0`. The TS errors that surface here are usually v3 -> v4 migration items: `c.jsonT`, `c.stream`, `c.env()` function form, `c.req.cookie`, removed `HonoRequest` accessor methods, `FC` without explicit children.

### 3. App-level tests

```bash
pnpm test
```

If using Vitest + `@cloudflare/vitest-pool-workers`, this runs inside the real workerd runtime with D1 / KV / R2 bindings.

### 4. Syntactic anti-pattern grep audit

Run these `grep` commands from the project root. Each one MUST return zero hits in `src/` (excluding tests / docs / migrations / generated `worker-configuration.d.ts`):

```bash
# v3-era removed APIs
grep -rn "c\.jsonT\b" src/
grep -rn "c\.streamText\(" src/   # the Context method form
grep -rn "c\.stream\(" src/        # the Context method form
grep -rn "c\.req\.cookie\(" src/
grep -rn "c\.env\(\)" src/
grep -rn "app\.showRoutes\(" src/
grep -rn "app\.handleEvent\(" src/
grep -rn "app\.fire\(" src/
grep -rn "app\.head\(" src/
grep -rn "from ['\"]hono/nextjs['\"]" src/
grep -rn "from ['\"]hono/middleware['\"]" src/
grep -rn "from ['\"]hono/cloudflare-workers['\"]" src/ | grep -i 'serveStatic'
grep -rn "from ['\"]https://deno\.land/x/hono" src/

# Workers gotchas
grep -rn "process\.env\." src/
grep -rn "node_compat" wrangler.toml wrangler.jsonc 2>/dev/null

# Express leakage
grep -rn "import.*supertest" src/ tests/
grep -rn "req\.body\b" src/ | grep -v 'c\.req\.body' | grep -v 'c\.req\.raw\.body'
grep -rn "res\.json\(" src/
grep -rn "(req, res, next)" src/
grep -rn "(err, req, res, next)" src/
grep -rn "from ['\"]cors['\"]" src/   # npm cors, not hono/cors

# Security
grep -rn "sameSite:\s*['\"]None['\"]" src/   # must always pair with secure:true
grep -rn "origin:\s*['\"]\*['\"]" src/ | grep -i 'credentials'
grep -rn "jwt({.*secret:\s*['\"]" src/   # hard-coded JWT secret string

# RPC bundle bloat
grep -rn "import\b.*[^t]\s*AppType" src/   # ensure import type, not value import
```

If any hit fires, fix the underlying code (see `hono-anti-patterns` rule for the BAD/CORRECT pair).

### 5. Optional: `hanko` plugin manifest validation

For projects that ship Claude Code plugin manifests:

```bash
hanko validate .
```

Cursor plugins use `.cursor-plugin/plugin.json` (not the Claude Code shape), so `hanko` does not apply here. The validate-plugin.sh script detects and skips this case automatically.

### 6. Smoke test the app

```bash
pnpm dev
```

In a separate terminal:

```bash
curl http://localhost:8787/                              # main route
curl -X POST http://localhost:8787/api/users \
  -H 'content-type: application/json' \
  -d '{"name": "Jane"}'                                  # validator path
curl -X POST http://localhost:8787/api/users \
  -H 'content-type: application/json' \
  -d '{ malformed'                                       # validator throws -> 400
curl http://localhost:8787/api/users/00000000-0000-0000-0000-000000000000  # 404 via c.json typed error
```

Expected: 200, 201, 400, 404 with JSON shapes matching your handlers.

## Decision tree

| Outcome | Action |
|---|---|
| `validate-plugin.sh` exit 0, `tsc` exit 0, tests pass, no grep hits | Ship |
| `validate-plugin.sh` reports em dash / emoji | Replace before commit |
| `tsc` errors on `c.jsonT` / `c.stream` / etc. | Run `/hono-migrate-to-v4` |
| Tests fail with "Context is not finalized" | Find the handler missing `return c.json(...)` (anti-pattern 1) |
| Tests fail with `c.req.valid('json')` is `never` | Move `zValidator` from `app.use` to route arg (anti-pattern 28) |
| Grep hit on `c.req.cookie` | Replace with `getCookie(c, 'name')` (anti-pattern 16) |
| Grep hit on `serveStatic` from `hono/cloudflare-workers` | Migrate to asset binding (anti-pattern 37) |
| Grep hit on `process.env.X` | Replace with `c.env.X` and add to `Bindings` (anti-pattern 34) |

## What this skill does NOT do

- Run end-to-end browser tests (use Playwright separately)
- Run load tests
- Lint TypeScript style (use ESLint / Biome separately)
- Audit npm dependencies for CVEs (use `npm audit` / Snyk / Dependabot)
