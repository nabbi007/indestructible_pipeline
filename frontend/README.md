# FinCorp Pipeline Health — Dashboard

A small, professional React dashboard that shows the **live health** of the
FinCorp service and its critical database, plus the supply-chain and
disaster-recovery controls protecting them.

Built with **Vite + React + TypeScript + Tailwind CSS**. The design is
intentionally restrained — neutral palette, generous whitespace, and status
colors (emerald / amber / rose) used only as small indicators, never as large
fills.

> **In production it's containerized:** the [Dockerfile](Dockerfile) builds the
> static assets and serves them with **nginx**, which also proxies `/api` to the
> API container (see [nginx.conf](nginx.conf)). The pipeline builds this image,
> scans it, and CodeDeploy runs it next to the API via docker-compose — so the
> browser hits one origin on port 80 (`VITE_API_BASE=""`). The local dev flow
> below is just for iterating on the UI.

## What it shows

| Section | Source | Notes |
|---------|--------|-------|
| **Application service** | live (`/api/status`) | Liveness + build version + region + host |
| **Critical database** | live (`/api/status`) | Reachability + latency. **This is the DR centerpiece** — it flips to *Unreachable* (rose) when the primary DB is deleted, and back to *Ready* (emerald) once restored in eu-central-1. |
| **Controls** | static posture | ECR immutability, the Trivy scan gate, and the cross-region backup configuration. |

It polls `GET /api/status` every 5 seconds.

## Run it locally

The dashboard talks to the FastAPI service. In one terminal run the API:

```bash
cd ../app
pip install -r requirements-dev.txt
uvicorn main:app --port 8000
# optional: point it at a real DB so the database card goes green
#   DB_HOST=... DB_PASSWORD=... uvicorn main:app --port 8000
```

In another terminal run the dashboard:

```bash
npm install
npm run dev          # http://localhost:5173  (proxies /api -> :8000)
```

> If `npm install` skips the build tools, your shell has `NODE_ENV=production`.
> Use `npm install --include=dev`.

## Build for production

```bash
npm run build        # type-checks, then emits static files to dist/
npm run preview      # serve the built output locally
```

To point the built app at a deployed API instead of the dev proxy, set
`VITE_API_BASE` (see `.env.example`) before building.

## Demo tip (DR drill)

Have the dashboard open during the DR walkthrough. When you run
`scripts/dr-simulate-failure.sh`, the **Critical database** card turns rose
("Unreachable") and the top-bar status drops to *Degraded*. After
`scripts/dr-restore.sh` and repointing `DB_HOST`, it returns to emerald
("Ready"). It's the clearest visual proof of the failover.
