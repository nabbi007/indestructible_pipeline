# FinCorp — The "Immutable & Indestructible" Pipeline

A hands-on lab with two halves:

1. **Immutable** — a secure, auditable software supply chain that produces Docker
   images that can never be tampered with or silently overwritten.
2. **Indestructible** — a cross-region disaster-recovery plan that can restore a
   critical database in another AWS region in **under 30 minutes**.

Everything here is **Infrastructure as Code** (Terraform) plus a few small shell
scripts, so the whole environment can be created, demonstrated, and torn down
repeatably.

---

## The big picture

```
                     PART 1 — IMMUTABLE SUPPLY CHAIN + DEPLOY  (eu-west-1)
  ┌──────────┐  git push  ┌──────────────┐  build+test  ┌───────────────┐
  │  GitHub   │ ─────────▶ │ CodePipeline │ ───────────▶ │   CodeBuild   │
  │  (main)   │ (CodeConn) │              │              │ (buildspec.yml)│
  └──────────┘            └──────────────┘              └───────┬───────┘
                                                                │  pip via CodeArtifact (private PyPI proxy)
                                                                │  builds API + WEB images
                                                                │  Trivy scan gate (High/Critical => FAIL)
                                                                ▼
                                                  ┌─────────────────────────┐
                                                  │  Amazon ECR (×2 repos)   │
                                                  │  • Tag IMMUTABILITY ON   │
                                                  │  • Scan-on-push ON       │
                                                  └────────────┬─────────────┘
                                                               │ CodeDeploy
                                                               ▼
                                                  ┌─────────────────────────┐
                                                  │  EC2 (docker compose)    │
                                                  │  web(nginx)+api → :80     │
                                                  │  nginx proxies /api       │
                                                  └─────────────────────────┘

                          PART 2 — INDESTRUCTIBLE DATABASE
        eu-west-1 (PRIMARY)                                eu-central-1 (DR)
  ┌────────────────────────┐     AWS Backup daily      ┌────────────────────────┐
  │  RDS PostgreSQL         │ ───── + copy_action ────▶ │  DR Backup Vault        │
  │  (the critical DB)      │                           │  (copied recovery pts)  │
  └───────────┬────────────┘                           └───────────┬────────────┘
              │ 💥 simulate failure (delete)                        │ restore
              ▼                                                     ▼
           (gone)                                      ┌────────────────────────┐
                                                        │ Restored RDS in eu-central-1│
                                                        │  ⏱ target RTO < 30 min   │
                                                        └────────────────────────┘
```

---

## Repository layout

| Path | What it is |
|------|------------|
| `app/` | A small FastAPI service + Dockerfile. Exposes `/api/status` for the dashboard. |
| `frontend/` | A React + TS + Tailwind **health dashboard** + its Dockerfile (nginx serves it and proxies `/api`). |
| `buildspec.yml` | CodeBuild: CodeArtifact login → test → build **both** images → **Trivy scan gate** → push immutable images → emit deploy bundle. |
| `appspec.yml` + `deploy/` | CodeDeploy spec + hooks that pull the images and run `docker compose up` on the instance. |
| `docker-compose.yml` | The runtime stack (web + api) that runs on the EC2 instance. |
| `terraform/` | All AWS infrastructure, organized as **reusable modules** (see below). The root just wires them together. |
| `scripts/` | Ops: `trigger-pipeline.sh` (manual run), and the DR drill: `dr-backup-now.sh`, `dr-simulate-failure.sh`, `dr-restore.sh`, `dr-repoint.sh`, `cleanup.sh`. |
| `docs/` | Detailed guides + the runbook (read these for the walkthrough). |

### Terraform module layout

The root module (`terraform/main.tf`) is thin wiring; each concern is a
single-responsibility module under `terraform/modules/`:

| Module | Responsibility |
|--------|----------------|
| `network/` | A small VPC + subnets + DB subnet group + SG. Instantiated **once per region**; primary also gets a public subnet + internet gateway (`enable_public = true`) for the EC2 instance. |
| `compute-ec2/` | An EC2 instance (Amazon Linux 2023) running Docker + the CodeDeploy agent. CodeDeploy deploys the compose stack to it; access via SSM (no SSH). |
| `kms/` | One customer-managed KMS key + alias. Instantiated **once per region**. |
| `backup-iam/` | The AWS Backup service role. Separate module so KMS→role and vault→KMS stays a clean DAG (no cycle). |
| `artifact-pipeline/` | The full CI/CD: CodeArtifact, two ECR repos, CodeBuild, **GitHub source (CodeConnections)**, **CodeDeploy** app/group, CodePipeline + IAM. |
| `database/` | The primary RDS instance + its generated master password (SSM SecureString). |
| `backup/` | Backup vaults (primary + DR), the daily plan with cross-region `copy_action`, and the tag selection. Uses two providers. |

## Documentation

- **[docs/01-artifact-pipeline.md](docs/01-artifact-pipeline.md)** — how the immutable supply chain works and why each control exists.
- **[docs/02-disaster-recovery.md](docs/02-disaster-recovery.md)** — the DR architecture (AWS Backup + cross-region copy + KMS).
- **[docs/03-dr-runbook.md](docs/03-dr-runbook.md)** — the step-by-step recovery runbook (the 30-minute drill).
- **[docs/04-deployment.md](docs/04-deployment.md)** — GitHub → CodeDeploy → EC2 + docker-compose.
- **[docs/walkthrough.md](docs/walkthrough.md)** — the end-to-end live demo script.

---

## Prerequisites

- AWS account with admin (this lab creates IAM, KMS, RDS, etc.).
- AWS CLI v2, Terraform ≥ 1.10, Docker, Python 3.12, `jq` — all already on this machine.
- A **GitHub repo** holding this code (set `github_repository` in `terraform.tfvars`).
- The S3 state bucket in `backend.tf` already created.
- Regions used: **eu-west-1** (primary) and **eu-central-1** (DR).

## Quick start

```bash
# 1. Provision everything (state in S3 with S3-native locking)
cd terraform
cp terraform.tfvars.example terraform.tfvars     # set github_repository = "owner/name"
terraform init
terraform apply

# 2. ONE-TIME: authorize the GitHub connection (it starts PENDING)
#    AWS Console → Developer Tools → Connections → select fincorp-github →
#    "Update pending connection" → authorize your GitHub. (ARN is in outputs.)
terraform output github_connection_arn

# 3. Deploy by pushing code
git push origin main        # triggers: build → scan → push → CodeDeploy → EC2
#    (or run it manually:)
cd .. && ./scripts/trigger-pipeline.sh

# 4. Open the running app + dashboard
terraform -chdir=terraform output -raw app_url      # http://<public-ip>  (web + /api)

# 5. The DR drill (see docs/03-dr-runbook.md for the narrated version)
./scripts/dr-backup-now.sh         # make + copy a recovery point to eu-central-1
./scripts/dr-simulate-failure.sh   # delete the primary DB (disaster!)
./scripts/dr-restore.sh            # restore in eu-central-1, prints RTO
./scripts/dr-repoint.sh <endpoint> # point the app at the restored DB + redeploy

# 6. Tear down to stop billing
./scripts/cleanup.sh
```

> **Cost note:** RDS `db.t3.micro`, a short-lived second DB in eu-central-1, KMS keys
> and backup storage. Pennies-to-a-dollar range if you run the drill and then
> `cleanup.sh` the same day. Don't leave it running.
