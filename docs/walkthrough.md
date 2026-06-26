# Live Walkthrough Script

A suggested running order for the demo/submission. Roughly 30–40 min of talking
plus AWS wait time. Have two terminals open and the AWS console handy
(switch regions: **eu-west-1** for the pipeline, **eu-central-1** for DR).

---

## 0. Provision (do this BEFORE the audience arrives)

```bash
cd terraform
terraform init
terraform apply        # set github_repository in terraform.tfvars first
terraform output       # ECR urls, pipeline name, app_url, github_connection_arn, ...
```
Then **authorize the GitHub connection once** (Console → Developer Tools →
Connections → `fincorp-github` → Update pending connection). Do a first
`git push origin main` so an image is built and the app is deployed before the demo.

---

## Act 1 — The Immutable Supply Chain (eu-west-1)

**Talking point:** "Every dependency comes through our own registry, every image
is scanned, and once published it can never be altered."

1. **Show CodeArtifact** as the PyPI proxy.
   - Console → CodeArtifact → `fincorp-domain` → `fincorp-pypi` (upstream
     `pypi-store` → public PyPI).

2. **Trigger by pushing code:**
   ```bash
   git commit --allow-empty -m "demo: trigger pipeline" && git push origin main
   ```
   Open CodePipeline (eu-west-1) and narrate: Source (GitHub) → BuildScanPush →
   Deploy (CodeDeploy).

3. **Show the build log** (CodeBuild): CodeArtifact login → tests → build **api +
   web** images → **Trivy scan both** → push.

4. **Prove the scan GATE works (the money shot):**
   - Edit `app/requirements.txt`, pin a deliberately old/vulnerable package; push.
   - Build goes **RED at the Trivy step**; nothing is pushed or deployed. Show
     ECR has no new tag.
   - Revert, push again, build goes **green** and CodeDeploy ships it.

5. **Prove IMMUTABILITY:**
   - Console → ECR → `fincorp-service` → show the SHA-tagged image + scan
     findings, and that "Tag immutability" = Enabled.
   - Try pushing the same tag again from the CLI → ECR rejects it.

6. **Open the running app (deployed by CodeDeploy):**
   ```bash
   open "$(terraform -chdir=terraform output -raw app_url)"
   ```
   The dashboard is served by nginx on the instance and proxies `/api` to the
   API — single origin, no localhost needed.

---

## Act 2 — The Indestructible Database (eu-west-1 → eu-central-1)

**Talking point:** "If we lose the primary region, the database comes back in
another region in under 30 minutes."

6. **Show the live primary DB** (RDS, eu-west-1, `fincorp-primary`) and the
   **AWS Backup plan** with its cross-region `copy_action` to eu-central-1.

7. **Stage a recovery point** (stands in for the daily scheduled run):
   ```bash
   ./scripts/dr-backup-now.sh
   ```
   Then show it has landed in the eu-central-1 DR vault.

8. **Simulate the disaster:**
   ```bash
   ./scripts/dr-simulate-failure.sh    # deletes the primary DB. Clock starts.
   ```
   Show in the eu-west-1 console that the database is gone.

9. **Recover in eu-central-1:**
   ```bash
   ./scripts/dr-restore.sh
   ```
   Narrate the restore job; end on the printed **endpoint** and **RTO < 30 min**.

10. **Repoint the app** at the restored DB and redeploy:
    ```bash
    ./scripts/dr-repoint.sh <endpoint-from-step-9>
    ```
    Keep the **dashboard** open — its *Critical database* card flips from rose
    ("Unreachable") back to emerald ("Ready") once the redeploy lands.

---

## Act 3 — Wrap up

- Recap the controls vs the requirements (use the checklist below).
- **Tear down:**
  ```bash
  ./scripts/cleanup.sh
  ```

---

## Requirements ↔ Evidence checklist

| Requirement | Where it's satisfied | Evidence to show |
|-------------|----------------------|------------------|
| CodeArtifact upstream proxy for pip | `modules/artifact-pipeline/codeartifact.tf`, `buildspec.yml` | CodeArtifact console; build log pip auth |
| GitHub push auto-triggers pipeline | `modules/artifact-pipeline/codedeploy.tf` (connection), `codepipeline.tf` | Push → pipeline starts |
| Pipeline builds + pushes to ECR | `modules/artifact-pipeline/codepipeline.tf`, `codebuild.tf` | CodePipeline run, ECR images (api + web) |
| Auto-deploy to environment (EC2) | CodeDeploy + `appspec.yml` + `deploy/` + `docker-compose.yml` | Deploy stage green; app_url serves the app |
| ECR Image Scanning enabled | `modules/artifact-pipeline/ecr.tf` (`scan_on_push`) | ECR scan findings tab |
| ECR Tag Immutability enabled | `modules/artifact-pipeline/ecr.tf` (`IMMUTABLE`) | ECR settings; failed re-push |
| Build fails on High/Critical | `buildspec.yml` (Trivy `--exit-code 1`) | Red build on vulnerable dep |
| RDS in primary region | `modules/database/` | RDS console (eu-west-1) |
| AWS Backup daily + cross-region copy | `modules/backup/` | Backup plan; recovery point in eu-central-1 |
| Simulate region failure | `scripts/dr-simulate-failure.sh` | DB deleted |
| Restore in DR region | `scripts/dr-restore.sh` | New DB in eu-central-1 + RTO printed |
