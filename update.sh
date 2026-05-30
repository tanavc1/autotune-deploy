#!/usr/bin/env bash
# update.sh — pull new autotune image with backup and automatic rollback
#
# Steps:
#   1. Back up SQLite DB
#   2. Record current image digest
#   3. Pull new image
#   4. Restart autotune
#   5. Health-check — roll back to previous digest on failure
set -euo pipefail

GREEN=$(tput setaf 2 2>/dev/null || true)
RED=$(tput setaf 1 2>/dev/null || true)
YELLOW=$(tput setaf 3 2>/dev/null || true)
RESET=$(tput sgr0 2>/dev/null || true)
BOLD=$(tput bold 2>/dev/null || true)

PORT=$(grep '^AUTOTUNE_PORT=' .env 2>/dev/null | cut -d= -f2 || echo "8765")
PORT=${PORT:-8765}
BASE="http://localhost:${PORT}"

# ── Capture current image digest for rollback ────────────────────────────────
CURRENT_ID=$(docker inspect tanavc1/llm-autotune:latest \
  --format '{{.Id}}' 2>/dev/null || echo "")

# ── Backup first ─────────────────────────────────────────────────────────────
echo "Backing up database..."
./backup.sh

# ── Pull new image ────────────────────────────────────────────────────────────
echo "Pulling latest autotune image..."
docker compose pull autotune

NEW_ID=$(docker inspect tanavc1/llm-autotune:latest \
  --format '{{.Id}}' 2>/dev/null || echo "")

if [ "$CURRENT_ID" = "$NEW_ID" ] && [ -n "$CURRENT_ID" ]; then
  echo "${YELLOW}Already on the latest image — no update needed.${RESET}"
  exit 0
fi

# ── Restart autotune ──────────────────────────────────────────────────────────
echo "Restarting autotune..."
docker compose up -d autotune

# ── Health check ──────────────────────────────────────────────────────────────
echo "Waiting for health check..."
HEALTHY=0
for i in $(seq 1 12); do
  sleep 5
  if curl -sf "${BASE}/health" > /dev/null 2>&1; then
    HEALTHY=1
    break
  fi
  echo "  attempt ${i}/12..."
done

if [ "$HEALTHY" -eq 1 ]; then
  echo "${GREEN}✓ Update successful.${RESET}"
  exit 0
fi

# ── Rollback ──────────────────────────────────────────────────────────────────
echo "${RED}✗ Health check failed — rolling back to previous image.${RESET}"
if [ -n "$CURRENT_ID" ]; then
  docker tag "$CURRENT_ID" tanavc1/llm-autotune:latest
  docker compose up -d autotune
  echo "${BOLD}Rolled back. Check logs: docker compose logs autotune${RESET}"
else
  echo "${RED}No previous image to roll back to. Check logs: docker compose logs autotune${RESET}"
fi
exit 1
