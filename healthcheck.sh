#!/usr/bin/env bash
# healthcheck.sh — end-to-end verification of the autotune stack
#
# Checks:
#   1. autotune /health responds
#   2. Ollama is reachable through autotune (/api/tags)
#   3. At least one model is available
#   4. Admin API rejects unauthenticated requests (auth is working)
#   5. Admin API accepts the configured admin key
set -euo pipefail

GREEN=$(tput setaf 2 2>/dev/null || true)
RED=$(tput setaf 1 2>/dev/null || true)
YELLOW=$(tput setaf 3 2>/dev/null || true)
RESET=$(tput sgr0 2>/dev/null || true)
BOLD=$(tput bold 2>/dev/null || true)

PORT=$(grep '^AUTOTUNE_PORT=' .env 2>/dev/null | cut -d= -f2 || echo "8765")
PORT=${PORT:-8765}
BASE="http://localhost:${PORT}"
ADMIN_KEY=$(grep '^AUTOTUNE_ADMIN_KEY=' .env 2>/dev/null | cut -d= -f2 || echo "")

PASS=0

ok()   { echo "  ${GREEN}✓${RESET}  $*"; }
fail() { echo "  ${RED}✗${RESET}  $*"; PASS=1; }
warn() { echo "  ${YELLOW}⚠${RESET}  $*"; }

echo ""
echo "${BOLD}autotune healthcheck${RESET} — ${BASE}"
echo ""

# 1. autotune health endpoint
if curl -sf "${BASE}/health" | grep -q "ok" 2>/dev/null; then
  ok "autotune is healthy"
else
  fail "autotune /health did not return ok — is it running? (docker compose ps)"
fi

# 2. Ollama reachable through autotune
if curl -sf "${BASE}/api/tags" > /dev/null 2>&1; then
  ok "Ollama is reachable through autotune"
else
  fail "Ollama not reachable — check: docker compose logs ollama"
fi

# 3. At least one model available
MODEL_COUNT=$(curl -sf "${BASE}/api/tags" 2>/dev/null | python3 -c \
  "import sys,json; d=json.load(sys.stdin); print(len(d.get('models',[])))" 2>/dev/null || echo "0")
if [ "$MODEL_COUNT" -gt 0 ]; then
  ok "${MODEL_COUNT} model(s) available"
else
  warn "No models pulled yet — open the dashboard and pull one from the Models tab"
fi

# 4. Auth rejects unauthenticated requests (AUTOTUNE_REQUIRE_API_KEY=1)
REQUIRE=$(grep '^AUTOTUNE_REQUIRE_API_KEY=' .env 2>/dev/null | cut -d= -f2 || echo "0")
if [ "${REQUIRE}" = "1" ]; then
  HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${BASE}/v1/models" 2>/dev/null || echo "000")
  if [ "$HTTP_CODE" = "401" ] || [ "$HTTP_CODE" = "403" ]; then
    ok "API auth is enforced (unauthenticated request → ${HTTP_CODE})"
  else
    fail "API auth may not be working — expected 401/403, got ${HTTP_CODE}"
  fi
else
  warn "AUTOTUNE_REQUIRE_API_KEY is not set to 1 — API is open to anyone who can reach port ${PORT}"
fi

# 5. Admin key works
if [ -n "$ADMIN_KEY" ]; then
  ADMIN_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
    -H "Authorization: Bearer ${ADMIN_KEY}" "${BASE}/admin/keys" 2>/dev/null || echo "000")
  if [ "$ADMIN_CODE" = "200" ]; then
    ok "Admin key is valid"
  else
    fail "Admin key rejected (HTTP ${ADMIN_CODE}) — check AUTOTUNE_ADMIN_KEY in .env"
  fi
else
  fail "AUTOTUNE_ADMIN_KEY is not set in .env"
fi

echo ""
if [ "$PASS" -eq 0 ]; then
  echo "  ${GREEN}${BOLD}All checks passed.${RESET}"
else
  echo "  ${RED}${BOLD}Some checks failed — see above.${RESET}"
fi
echo ""
exit $PASS
