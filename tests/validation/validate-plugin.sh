#!/usr/bin/env bash
# Validates the roninforge-hono plugin structure and content.
# Run from the repository root: ./tests/validation/validate-plugin.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ERRORS=0
WARNINGS=0

red()    { printf "\033[31m%s\033[0m\n" "$1"; }
green()  { printf "\033[32m%s\033[0m\n" "$1"; }
yellow() { printf "\033[33m%s\033[0m\n" "$1"; }

error() { red "ERROR: $1"; ERRORS=$((ERRORS + 1)); }
warn()  { yellow "WARN:  $1"; WARNINGS=$((WARNINGS + 1)); }
pass()  { green "PASS:  $1"; }

echo "=== Plugin Structure Validation ==="
echo ""

# 1. plugin.json exists and is valid JSON
PLUGIN_JSON="$REPO_ROOT/.cursor-plugin/plugin.json"
if [ -f "$PLUGIN_JSON" ]; then
    if command -v jq >/dev/null 2>&1; then
        if jq empty "$PLUGIN_JSON" >/dev/null 2>&1; then
            pass "plugin.json is valid JSON (jq)"
            for field in name version description author license; do
                if [ "$(jq -r "has(\"$field\")" "$PLUGIN_JSON")" = "true" ]; then
                    pass "plugin.json has '$field' field"
                else
                    warn "plugin.json missing recommended '$field' field"
                fi
            done
            NAME_VAL=$(jq -r '.name' "$PLUGIN_JSON")
            if [ "$NAME_VAL" = "roninforge-hono" ]; then
                pass "plugin.json name is roninforge-hono"
            else
                error "plugin.json name is '$NAME_VAL', expected 'roninforge-hono'"
            fi
        else
            error "plugin.json is not valid JSON"
        fi
    elif command -v python3 >/dev/null 2>&1; then
        if python3 -c "import json; json.load(open('$PLUGIN_JSON'))" 2>/dev/null; then
            pass "plugin.json is valid JSON (python3 fallback)"
        else
            error "plugin.json is not valid JSON"
        fi
    else
        warn "Neither jq nor python3 available; skipping JSON validation"
    fi
else
    error ".cursor-plugin/plugin.json not found"
fi

echo ""
echo "=== Rule Files ==="
echo ""

RULE_COUNT=0
for rule_file in "$REPO_ROOT"/rules/*.mdc; do
    [ -f "$rule_file" ] || continue
    RULE_COUNT=$((RULE_COUNT + 1))
    fname=$(basename "$rule_file")

    first_line=$(head -1 "$rule_file")
    if [ "$first_line" = "---" ]; then
        pass "$fname has YAML frontmatter"

        if grep -qE "^description:" "$rule_file"; then
            pass "$fname has description"
        else
            error "$fname missing 'description' in frontmatter"
        fi

        if grep -qE "^alwaysApply:" "$rule_file"; then
            pass "$fname has alwaysApply"
        else
            error "$fname missing 'alwaysApply' in frontmatter"
        fi

        if grep -qE "^globs:" "$rule_file" || grep -qE "^alwaysApply:[[:space:]]*true" "$rule_file"; then
            pass "$fname has scope (globs or alwaysApply: true)"
        else
            warn "$fname has neither globs nor alwaysApply: true (may never fire)"
        fi
    else
        error "$fname missing YAML frontmatter (must start with ---)"
    fi

    LINES=$(wc -l < "$rule_file" | tr -d ' ')
    if [ "$LINES" -lt 1500 ]; then
        pass "$fname is $LINES lines (under 1500)"
    else
        warn "$fname is $LINES lines (consider splitting)"
    fi
done

if [ "$RULE_COUNT" -ge 10 ]; then
    pass "Found $RULE_COUNT rule files (target 10+)"
else
    warn "Found $RULE_COUNT rule files (target 10+)"
fi

echo ""
echo "=== Skill Files ==="
echo ""

SKILL_COUNT=0
for skill_dir in "$REPO_ROOT"/skills/*/; do
    [ -d "$skill_dir" ] || continue
    skill_name=$(basename "$skill_dir")

    if [ -f "$skill_dir/SKILL.md" ]; then
        SKILL_COUNT=$((SKILL_COUNT + 1))
        pass "Skill '$skill_name' has SKILL.md"

        first_line=$(head -1 "$skill_dir/SKILL.md")
        if [ "$first_line" = "---" ]; then
            pass "Skill '$skill_name' has YAML frontmatter"

            if grep -qE "^name:" "$skill_dir/SKILL.md"; then
                SKILL_NAME_VALUE=$(grep "^name:" "$skill_dir/SKILL.md" | head -1 | sed 's/name: *//' | tr -d '"')
                if [ "$SKILL_NAME_VALUE" = "$skill_name" ]; then
                    pass "Skill '$skill_name' name matches directory"
                else
                    error "Skill name '$SKILL_NAME_VALUE' does not match directory '$skill_name'"
                fi
            else
                error "Skill '$skill_name' missing 'name' in frontmatter"
            fi

            if grep -qE "^description:" "$skill_dir/SKILL.md"; then
                pass "Skill '$skill_name' has description"
            else
                error "Skill '$skill_name' missing 'description' in frontmatter"
            fi
        else
            error "Skill '$skill_name' SKILL.md missing YAML frontmatter"
        fi
    else
        error "Skill directory '$skill_name' missing SKILL.md"
    fi
done

if [ "$SKILL_COUNT" -ge 5 ]; then
    pass "Found $SKILL_COUNT skills (target 5+)"
else
    warn "Found $SKILL_COUNT skills (target 5+)"
fi

echo ""
echo "=== Agent Files ==="
echo ""

AGENT_COUNT=0
for agent_file in "$REPO_ROOT"/agents/*.md; do
    [ -f "$agent_file" ] || continue
    AGENT_COUNT=$((AGENT_COUNT + 1))
    fname=$(basename "$agent_file")

    first_line=$(head -1 "$agent_file")
    if [ "$first_line" = "---" ]; then
        pass "Agent '$fname' has YAML frontmatter"
        grep -qE "^name:" "$agent_file" && pass "Agent '$fname' has name" || error "Agent '$fname' missing 'name'"
        grep -qE "^description:" "$agent_file" && pass "Agent '$fname' has description" || warn "Agent '$fname' missing description"
    else
        error "Agent '$fname' missing YAML frontmatter"
    fi
done

[ "$AGENT_COUNT" -ge 1 ] && pass "Found $AGENT_COUNT agent file(s)" || warn "No agent files found"

echo ""
echo "=== Required Files ==="
echo ""

for req_file in README.md LICENSE CHANGELOG.md; do
    if [ -f "$REPO_ROOT/$req_file" ]; then
        pass "$req_file exists"
    else
        error "$req_file not found"
    fi
done

echo ""
echo "=== Em dash / emoji audit ==="
echo ""

# U+2014 EM DASH; never allowed.
EMDASH_HITS=$(grep -rln $'\xe2\x80\x94' "$REPO_ROOT/rules" "$REPO_ROOT/skills" "$REPO_ROOT/agents" "$REPO_ROOT/README.md" "$REPO_ROOT/CHANGELOG.md" 2>/dev/null || true)
if [ -z "$EMDASH_HITS" ]; then
    pass "No em dashes (U+2014) in rules / skills / agents / README / CHANGELOG"
else
    error "Em dash (U+2014) found in:"
    echo "$EMDASH_HITS"
fi

# Any emoji presence.
EMOJI_HITS=$(grep -rlnP '[\x{1F300}-\x{1FAFF}\x{2600}-\x{27BF}\x{1F000}-\x{1F9FF}]' "$REPO_ROOT/rules" "$REPO_ROOT/skills" "$REPO_ROOT/agents" "$REPO_ROOT/README.md" "$REPO_ROOT/CHANGELOG.md" 2>/dev/null || true)
if [ -z "$EMOJI_HITS" ]; then
    pass "No emojis in rules / skills / agents / README / CHANGELOG"
else
    error "Emoji found in:"
    echo "$EMOJI_HITS"
fi

echo ""
echo "=== Hono v5 hallucination audit ==="
echo ""

# No Hono v5 exists; flag actual VERSION PINS to 5.x (the unambiguous hallucination signature).
# Prose discussion of "no v5 exists" is legitimate and NOT flagged here.
HONO_V5_PINS=$(grep -rEn '"hono"[[:space:]]*:[[:space:]]*"[\^~]?5\.' \
    "$REPO_ROOT/rules" "$REPO_ROOT/skills" "$REPO_ROOT/agents" "$REPO_ROOT/README.md" "$REPO_ROOT/CHANGELOG.md" "$REPO_ROOT/tests/fixtures/correct-sample" 2>/dev/null || true)
if [ -z "$HONO_V5_PINS" ]; then
    pass "No 'hono ^5.x' version pins (v5 does not exist)"
else
    error "Hono v5 version pin found (no v5 exists):"
    echo "$HONO_V5_PINS"
fi

echo ""
echo "=== Fixture audit (correct-sample) ==="
echo ""

CORRECT_DIR="$REPO_ROOT/tests/fixtures/correct-sample"
ANTI_DIR="$REPO_ROOT/tests/fixtures/anti-pattern-sample"

if [ -d "$CORRECT_DIR" ]; then
    pass "correct-sample fixture directory exists"

    # Banned patterns in correct-sample:
    JSON_T=$(grep -rEn --include='*.ts' --include='*.tsx' '\.jsonT\(' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    STREAM_CTX=$(grep -rEn --include='*.ts' --include='*.tsx' 'c\.streamText\(|c\.stream\(' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    REQ_COOKIE=$(grep -rEn --include='*.ts' --include='*.tsx' '\.req\.cookie\(' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    ENV_FN=$(grep -rEn --include='*.ts' --include='*.tsx' 'c\.env\(\)' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    SHOW_ROUTES=$(grep -rEn --include='*.ts' --include='*.tsx' 'app\.showRoutes\(' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    HANDLE_EVENT=$(grep -rEn --include='*.ts' --include='*.tsx' 'app\.handleEvent\(' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    MIDDLEWARE_BARREL=$(grep -rEn --include='*.ts' --include='*.tsx' "from ['\"]hono/middleware['\"]" "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    NEXTJS_IMPORT=$(grep -rEn --include='*.ts' --include='*.tsx' "from ['\"]hono/nextjs['\"]" "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    DEPRECATED_SERVESTATIC=$(grep -rEn --include='*.ts' --include='*.tsx' "serveStatic.*from ['\"]hono/cloudflare-workers['\"]|from ['\"]hono/cloudflare-workers['\"].*serveStatic" "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    PROCESS_ENV=$(grep -rEn --include='*.ts' --include='*.tsx' 'process\.env\.' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    EXPRESS_NEXT=$(grep -rEn --include='*.ts' --include='*.tsx' '\(req,\s*res,\s*next\)|\(err,\s*req,\s*res,\s*next\)' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    SUPERTEST=$(grep -rEn --include='*.ts' --include='*.tsx' "from ['\"]supertest['\"]" "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    NODE_COMPAT=$(grep -rEn '"node_compat"' "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    SAMESITE_NONE_INSECURE=$(grep -rEn --include='*.ts' --include='*.tsx' "sameSite:\s*['\"]None['\"]" "$CORRECT_DIR" 2>/dev/null | grep -vE 'secure:\s*true' | head -3 || true)
    DEPRECATED_LUCIA=$(grep -rEn --include='*.ts' --include='*.tsx' --include='package.json' "['\"]lucia['\"]" "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    DEPRECATED_HONO_SENTRY=$(grep -rEn --include='*.ts' --include='*.tsx' --include='package.json' "['\"]@hono/sentry['\"]" "$CORRECT_DIR" 2>/dev/null | head -3 || true)
    APP_HANDLEEVENT=$(grep -rEn --include='*.ts' --include='*.tsx' "addEventListener\(['\"]fetch['\"]" "$CORRECT_DIR" 2>/dev/null | head -3 || true)

    VIOLATIONS=0
    [ -n "$JSON_T" ] && { error "correct-sample uses c.jsonT (anti-pattern 13):"; echo "$JSON_T"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$STREAM_CTX" ] && { error "correct-sample uses c.stream/c.streamText Context methods (anti-pattern 14):"; echo "$STREAM_CTX"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$REQ_COOKIE" ] && { error "correct-sample uses c.req.cookie (anti-pattern 16):"; echo "$REQ_COOKIE"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$ENV_FN" ] && { error "correct-sample uses c.env() function form (anti-pattern 17):"; echo "$ENV_FN"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$SHOW_ROUTES" ] && { error "correct-sample uses app.showRoutes (anti-pattern 18):"; echo "$SHOW_ROUTES"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$HANDLE_EVENT" ] && { error "correct-sample uses app.handleEvent (anti-pattern 15; removed in v4):"; echo "$HANDLE_EVENT"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$MIDDLEWARE_BARREL" ] && { error "correct-sample imports from hono/middleware barrel (anti-pattern 20):"; echo "$MIDDLEWARE_BARREL"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$NEXTJS_IMPORT" ] && { error "correct-sample imports from hono/nextjs (anti-pattern 19):"; echo "$NEXTJS_IMPORT"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$DEPRECATED_SERVESTATIC" ] && { error "correct-sample uses deprecated serveStatic from hono/cloudflare-workers (anti-pattern 37):"; echo "$DEPRECATED_SERVESTATIC"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$PROCESS_ENV" ] && { error "correct-sample uses process.env in Workers code (anti-pattern 34):"; echo "$PROCESS_ENV"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$EXPRESS_NEXT" ] && { error "correct-sample uses Express (req,res,next) middleware shape (anti-pattern 3/4):"; echo "$EXPRESS_NEXT"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$SUPERTEST" ] && { error "correct-sample imports supertest (anti-pattern 12):"; echo "$SUPERTEST"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$NODE_COMPAT" ] && { error "correct-sample uses node_compat flag instead of nodejs_compat (anti-pattern 36):"; echo "$NODE_COMPAT"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$SAMESITE_NONE_INSECURE" ] && { error "correct-sample has sameSite:'None' without secure:true (anti-pattern 46):"; echo "$SAMESITE_NONE_INSECURE"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$DEPRECATED_LUCIA" ] && { error "correct-sample references deprecated lucia (March 2025):"; echo "$DEPRECATED_LUCIA"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$DEPRECATED_HONO_SENTRY" ] && { error "correct-sample uses @hono/sentry (deprecated by Sentry; use @sentry/hono):"; echo "$DEPRECATED_HONO_SENTRY"; VIOLATIONS=$((VIOLATIONS+1)); }
    [ -n "$APP_HANDLEEVENT" ] && { error "correct-sample uses addEventListener('fetch') (Service Worker; removed in v4):"; echo "$APP_HANDLEEVENT"; VIOLATIONS=$((VIOLATIONS+1)); }

    [ "$VIOLATIONS" -eq 0 ] && pass "correct-sample fixture is free of v3-era / Express-leakage / security anti-patterns"

    # Pinned versions in correct-sample/package.json
    if [ -f "$CORRECT_DIR/package.json" ] && command -v jq >/dev/null 2>&1; then
        HONO_VER=$(jq -r '.dependencies.hono // ""' "$CORRECT_DIR/package.json")
        case "$HONO_VER" in
            ^4.*|~4.*|4.*) pass "correct-sample pins hono $HONO_VER" ;;
            "") error "correct-sample package.json does not declare hono" ;;
            *) error "correct-sample hono pin '$HONO_VER' is not ^4.x" ;;
        esac

        ZOD_VALIDATOR=$(jq -r '.dependencies."@hono/zod-validator" // ""' "$CORRECT_DIR/package.json")
        [ -n "$ZOD_VALIDATOR" ] && pass "correct-sample pins @hono/zod-validator $ZOD_VALIDATOR"
    fi
else
    warn "correct-sample fixture directory not found"
fi

echo ""
echo "=== Fixture audit (anti-pattern-sample) ==="
echo ""

if [ -d "$ANTI_DIR" ]; then
    pass "anti-pattern-sample fixture directory exists"

    TOTAL_ANTI=0
    # Tracked violation patterns (each grep -c counts lines matching per file; awk sums).
    ANTI_HITS=$(grep -rEc 'c\.jsonT\(|c\.streamText\(|c\.req\.cookie\(|c\.env\(\)|app\.showRoutes\(|app\.handleEvent\(|app\.fire\(|app\.head\(|from .hono/middleware.|from .hono/nextjs.|from .hono/cloudflare-workers..*serveStatic|process\.env\.|\(req,\s*res,\s*next\)|\(err,\s*req,\s*res,\s*next\)|from .cors.|from .supertest.|origin:\s*..\*..*credentials:\s*true|secret:\s*.[A-Za-z0-9_-]+.|sameSite:\s*.None.[^,]*[^a-zA-Z]secure|c\.notFound\(\)' "$ANTI_DIR" 2>/dev/null | awk -F: '{s+=$2} END {print s+0}')
    TOTAL_ANTI=$((TOTAL_ANTI + ANTI_HITS))

    # node_compat in wrangler.toml / wrangler.jsonc
    NODE_COMPAT_HITS=$(grep -rEc '"node_compat"|"node_compat"' "$ANTI_DIR" 2>/dev/null | awk -F: '{s+=$2} END {print s+0}')
    TOTAL_ANTI=$((TOTAL_ANTI + NODE_COMPAT_HITS))

    if [ "$TOTAL_ANTI" -ge 8 ]; then
        pass "anti-pattern-sample contains $TOTAL_ANTI tracked violations (target 8+)"
    else
        warn "anti-pattern-sample has only $TOTAL_ANTI tracked violations (target 8+)"
    fi
else
    warn "anti-pattern-sample fixture directory not found"
fi

echo ""
echo "=== Hanko (optional) ==="
echo ""

if command -v hanko >/dev/null 2>&1; then
    if [ -f "$REPO_ROOT/.claude-plugin/plugin.json" ] || [ -f "$REPO_ROOT/.claude-plugin/marketplace.json" ]; then
        HANKO_SUB="validate"
        hanko --help 2>&1 | grep -qE '\bcheck\b' && HANKO_SUB="check"
        HANKO_OUT=$(hanko "$HANKO_SUB" "$REPO_ROOT" 2>&1) \
            && pass "hanko $HANKO_SUB passed" \
            || { error "hanko $HANKO_SUB failed"; echo "$HANKO_OUT"; }
    else
        green "INFO:  hanko installed but this is a Cursor plugin (.cursor-plugin/) - hanko targets Claude Code plugins (.claude-plugin/). Skipping."
    fi
else
    warn "hanko not installed; skipping plugin manifest validation. Install: https://github.com/RoninForge/hanko"
fi

echo ""
echo "=== Summary ==="
echo ""
echo "Errors:   $ERRORS"
echo "Warnings: $WARNINGS"
echo ""

if [ "$ERRORS" -gt 0 ]; then
    red "FAILED - fix $ERRORS error(s) before submission"
    exit 1
elif [ "$WARNINGS" -gt 0 ]; then
    yellow "PASSED with $WARNINGS warning(s)"
    exit 0
else
    green "ALL CHECKS PASSED"
    exit 0
fi
