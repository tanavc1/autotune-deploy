# autotune-deploy

Deploy autotune — a private AI gateway for your team — in under 10 minutes.

Autotune sits in front of Ollama and gives you:
- An OpenAI-compatible API endpoint your whole team shares
- API key auth so you control who can use it
- A dashboard showing usage, TTFT, KV cache savings, and slow requests
- All models, prompts, and logs staying fully local

## Requirements

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (Mac, Windows, Linux)
- 8 GB RAM minimum (16 GB recommended for 8B+ models)

## Install

```bash
git clone https://github.com/tanavc1/autotune-deploy
cd autotune-deploy
./start.sh
```

`start.sh` generates a secure admin key, writes `.env`, pulls images, and starts everything. It prints your dashboard password — save it.

Open **http://localhost:8765/dashboard**, sign in, and follow the onboarding checklist.

## First steps after install

1. **Pull a model** — Models tab → type a model name (e.g. `qwen3:8b`) → Pull
2. **Create an API key** — Keys tab → New Key
3. **Connect your app** — set `base_url = http://localhost:8765/v1` and your new key as the bearer token
4. **Run a benchmark** — `autotune proof --model qwen3:8b` (requires `pip install llm-autotune`)

## Daily commands

```bash
docker compose up -d       # start
docker compose down        # stop
./update.sh                # pull new image (backs up DB, rolls back on failure)
./backup.sh                # back up SQLite DB to ./backups/
./healthcheck.sh           # verify everything is working
```

## NVIDIA GPU

```bash
docker compose -f docker-compose.yml -f docker-compose.gpu.yml up -d
```

## Configuration

All settings live in `.env`. The defaults are safe for a first install — the only required change is setting `AUTOTUNE_ADMIN_KEY`, which `start.sh` handles automatically.

| Variable | Default | Purpose |
|----------|---------|---------|
| `AUTOTUNE_ADMIN_KEY` | _(required)_ | Dashboard login + admin API |
| `AUTOTUNE_REQUIRE_API_KEY` | `1` | Require API key on all `/v1` requests |
| `AUTOTUNE_PORT` | `8765` | Host port |
| `AUTOTUNE_OLLAMA_URL` | `http://ollama:11434` | Internal — do not change |
| `AUTOTUNE_LOG_PROMPTS` | `0` | `1` to enable conversation history in the dashboard |
| `OLLAMA_MODEL` | _(empty)_ | Model to pull on first boot |

## Security notes

- Ollama is **not exposed** to the host — it is only reachable through autotune's internal Docker network
- All inference requests require an API key (`AUTOTUNE_REQUIRE_API_KEY=1` by default)
- Prompts and completions are **not written to disk** by default (`AUTOTUNE_LOG_PROMPTS=0`)
- The admin key is stored only in `.env` — never committed to version control

## Updating

```bash
./update.sh
```

This backs up the database, pulls the new image, restarts autotune, and runs a health check. If the health check fails, it automatically rolls back to the previous image.

## Backup and restore

```bash
./backup.sh                             # creates backups/YYYY-MM-DD-HHMMSS/autotune.db
docker compose cp backups/.../autotune.db autotune:/data/autotune/autotune.db
docker compose restart autotune         # apply restored DB
```
