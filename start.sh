#!/usr/bin/env bash
# start.sh — first-run setup and launch
#
# What this does:
#   1. Generates a secure admin key and writes .env (skipped if .env exists)
#   2. Pulls the latest images
#   3. Starts autotune and Ollama in the background
#   4. Prints the dashboard URL and admin key
set -euo pipefail

BOLD=$(tput bold 2>/dev/null || true)
RESET=$(tput sgr0 2>/dev/null || true)
GREEN=$(tput setaf 2 2>/dev/null || true)
CYAN=$(tput setaf 6 2>/dev/null || true)
YELLOW=$(tput setaf 3 2>/dev/null || true)

# ── Generate .env if it doesn't exist ────────────────────────────────────────
if [ ! -f .env ]; then
  if [ ! -f .env.example ]; then
    echo "Error: .env.example not found. Are you in the autotune-deploy directory?" >&2
    exit 1
  fi

  cp .env.example .env

  if command -v openssl &>/dev/null; then
    KEY=$(openssl rand -hex 32)
  else
    KEY=$(python3 -c "import secrets; print(secrets.token_hex(32))")
  fi

  # Works on both macOS (BSD sed) and Linux (GNU sed)
  if sed --version 2>/dev/null | grep -q GNU; then
    sed -i "s|^AUTOTUNE_ADMIN_KEY=\$|AUTOTUNE_ADMIN_KEY=${KEY}|" .env
  else
    sed -i '' "s|^AUTOTUNE_ADMIN_KEY=\$|AUTOTUNE_ADMIN_KEY=${KEY}|" .env
  fi

  echo ""
  echo "${BOLD}${CYAN}autotune${RESET} — first-run setup"
  echo ""
  echo "  ${GREEN}✓${RESET} Generated admin key and wrote .env"
  echo ""
  echo "  ${BOLD}${YELLOW}Save this — it's your dashboard password:${RESET}"
  echo "  ${BOLD}${KEY}${RESET}"
  echo ""
  echo "  (Also stored in .env — keep that file secret)"
  echo ""
fi

# ── Pull latest images ────────────────────────────────────────────────────────
echo "Pulling images..."
docker compose pull

# ── Start services ────────────────────────────────────────────────────────────
docker compose up -d

PORT=$(grep '^AUTOTUNE_PORT=' .env 2>/dev/null | cut -d= -f2 || echo "8765")
PORT=${PORT:-8765}

echo ""
echo "  ${GREEN}✓${RESET} autotune is running"
echo ""
echo "  Dashboard → ${BOLD}http://localhost:${PORT}/dashboard${RESET}"
echo "  API       → ${BOLD}http://localhost:${PORT}/v1${RESET}"
echo ""
echo "  Run ${BOLD}./healthcheck.sh${RESET} to verify everything is working."
echo ""
