# Deployment — GitHub → CodeDeploy → EC2 (docker-compose)

How a code change becomes a running app, and where it runs.

```
git push main ─▶ CodePipeline ─▶ CodeBuild ─▶ ECR (api+web) ─▶ CodeDeploy ─▶ EC2
   (CodeConnections)              build+scan+push                 docker compose up
```

## The running stack

A single EC2 instance (Amazon Linux 2023) in a **public subnet** runs two
containers via [docker-compose.yml](../docker-compose.yml):

- **web** (nginx) — serves the React dashboard on port 80 and reverse-proxies
  `/api` to the api container. One origin, no CORS.
- **api** (FastAPI) — talks to RDS.

Why docker-compose: two containers on one box with a shared network and a single
`up`/`down`. nginx proxying `/api` means the browser only ever hits port 80.

## How a deploy happens

1. **Trigger** — a push to `main` (the GitHub connection auto-starts the
   pipeline). Manual: `./scripts/trigger-pipeline.sh`.
2. **Build** — CodeBuild builds + Trivy-scans + pushes **both** images with the
   git SHA tag, then emits a deploy bundle: `appspec.yml`,
   `docker-compose.yml`, `deploy/scripts/*`, and `deploy/images.env` (the exact
   image URIs to run).
3. **Deploy** — CodeDeploy copies the bundle to `/opt/fincorp` on the instance
   and runs the hooks in [appspec.yml](../appspec.yml):
   - `ApplicationStop` → `deploy/scripts/stop.sh` (`docker compose down`).
   - `AfterInstall` → `deploy/scripts/deploy.sh`: ECR login, read
     `images.env` + config from SSM, write `.env`, `docker compose pull && up -d`.

## Configuration & secrets (no secrets in the image)

- **Non-secret config** lives in SSM `/<project>/app/env` (DB_HOST, DB_NAME,
  DB_USER, DEPLOY_REGION) — written by Terraform.
- **DB password** lives in SSM `/<project>/db/password` (SecureString).
- The deploy hook reads both at deploy time and writes a local `.env` for compose.
  The image itself contains no credentials.

## Access (no SSH)

The instance has no SSH port open. Use **SSM Session Manager**:

```bash
aws ssm start-session --target "$(terraform -chdir=terraform output -raw app_instance_id)" --region eu-west-1
# then, on the box:
cd /opt/fincorp && docker compose ps && docker compose logs --tail=50
```

## One-time GitHub authorization

The CodeConnections connection is created **PENDING**. Authorize it once:
Console → Developer Tools → Connections → `fincorp-github` → *Update pending
connection* → authorize GitHub. The ARN is in `terraform output
github_connection_arn`. Until authorized, the Source stage can't pull.

## Relationship to DR

After a DR restore (database now in eu-central-1), repoint the app:

```bash
./scripts/dr-repoint.sh <restored-db-endpoint>
```

This updates `/<project>/app/env` (DB_HOST) and re-runs the pipeline, which
redeploys the same stack pointed at the recovered database. The dashboard's
database card returns to **Ready**.
