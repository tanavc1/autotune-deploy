#!/usr/bin/env bash
# backup.sh — copy the autotune SQLite DB out of its Docker volume
#
# Backups are written to ./backups/YYYY-MM-DD-HHMMSS/autotune.db
# The autotune container must be running.
set -euo pipefail

GREEN=$(tput setaf 2 2>/dev/null || true)
RESET=$(tput sgr0 2>/dev/null || true)

DATE=$(date +%Y-%m-%d-%H%M%S)
DEST="backups/${DATE}"
mkdir -p "$DEST"

# Copy DB out of the running container (safe — SQLite WAL mode)
docker compose cp autotune:/data/autotune/autotune.db "${DEST}/autotune.db"

SIZE=$(du -sh "${DEST}/autotune.db" | cut -f1)
echo "${GREEN}✓${RESET} Backup written to ${DEST}/autotune.db (${SIZE})"

# Keep only the 10 most recent backups
cd backups
ls -dt */ 2>/dev/null | tail -n +11 | xargs -r rm -rf
cd ..
