# DR Runbook — Restore the Critical Database in eu-central-1

**Objective:** recover the FinCorp PostgreSQL database in the DR region
(eu-central-1) within **30 minutes** of a primary-region (eu-west-1) failure.

This is the operational checklist. For the *why*, see
[02-disaster-recovery.md](02-disaster-recovery.md).

| | |
|---|---|
| **Primary region** | eu-west-1 |
| **DR region** | eu-central-1 |
| **RTO target** | 30 minutes |
| **Pre-reqs** | `terraform apply` already done; AWS CLI authenticated; `jq` installed |

---

## ⏱ At-a-glance

| Step | Command | What happens |
|------|---------|--------------|
| 0. Pre-stage backup | `./scripts/dr-backup-now.sh` | Backup + copy a recovery point to eu-central-1 (done *before* the disaster). |
| 1. Disaster strikes | `./scripts/dr-simulate-failure.sh` | Primary RDS deleted. Clock starts. |
| 2. Recover | `./scripts/dr-restore.sh` | Restore RDS in eu-central-1, prints endpoint + RTO. |
| 3. Repoint app | `export DB_HOST=<new-endpoint>` | App's `/readyz` flips back to `ready`. |

---

## Step 0 — Ensure a recovery point exists in the DR region

In production the daily plan already did this. For the drill, create one now:

```bash
./scripts/dr-backup-now.sh
```

This (1) takes an on-demand backup of the primary RDS into the eu-west-1 vault and
(2) copies it to the eu-central-1 DR vault. Confirm it landed:

```bash
aws backup list-recovery-points-by-backup-vault \
  --backup-vault-name fincorp-dr-vault --region eu-central-1 \
  --query 'RecoveryPoints[].{Arn:RecoveryPointArn,Status:Status,Created:CreationDate}'
```

You should see at least one `COMPLETED` recovery point. **Do not proceed until you
do** — this copy is the only thing that survives the next step.

---

## Step 1 — Simulate the regional failure

```bash
./scripts/dr-simulate-failure.sh
```

- Prompts you to type the DB identifier to confirm (it's destructive).
- Records the disaster start time to `.dr-disaster-started-at` (used to measure
  RTO).
- Deletes the primary RDS in eu-west-1 with **no final snapshot** — simulating
  total loss of the primary database.

Verify it's gone:

```bash
aws rds describe-db-instances --db-instance-identifier fincorp-primary \
  --region eu-west-1
# => "DBInstanceNotFound" (or status "deleting")
```

---

## Step 2 — Recover in eu-central-1

```bash
./scripts/dr-restore.sh
```

The script:
1. finds the latest recovery point in the eu-central-1 DR vault,
2. reads its restore metadata and overrides the identifier, **DR subnet group**
   and **DR security group**,
3. starts an AWS Backup restore job (`resource-type RDS`),
4. waits until the new instance is `available`,
5. prints the **new endpoint** and the **elapsed recovery time vs the 30-min
   target**.

Expected tail:

```
# RECOVERY COMPLETE in eu-central-1
# New database: fincorp-primary-dr-restored
# Endpoint:     fincorp-primary-dr-restored.xxxx.eu-central-1.rds.amazonaws.com:5432
>> Recovery Time (RTO): ~12 minutes (target: 30).
```

---

## Step 3 — Repoint the application

The app runs on the EC2 instance. `dr-repoint.sh` updates the app's `DB_HOST`
config in SSM to the **recovered** endpoint and re-runs the pipeline, which
redeploys the stack via CodeDeploy:

```bash
./scripts/dr-repoint.sh <endpoint-from-step-2>

# then confirm against the running app:
curl "$(terraform -chdir=terraform output -raw app_url)/api/status"
# => database.reachable: true
```

Or watch it on the **dashboard**: the *Critical database* card flips from rose
("Unreachable") back to emerald ("Ready") once the repointed app reaches the
restored database.

> In a real failover the app's `DB_HOST` comes from config/secrets and you'd also
> update Route 53. Here, `/readyz` (and the dashboard) is the single signal that
> the service is healthy against the recovered database.

---

## Rollback / cleanup

After the drill, tear everything down to stop billing:

```bash
./scripts/cleanup.sh
```

This deletes the restored DR database (which Terraform doesn't track), empties the
backup vaults, and runs `terraform destroy`.

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---------|-------------|-----|
| `No recovery point found` in step 2 | Step 0 didn't finish copying | Re-run `dr-backup-now.sh`; wait for `COMPLETED`. |
| Restore job `FAILED` with KMS error | DR key policy doesn't allow the backup role | Confirm `kms.tf` applied; the role ARN is in the eu-central-1 key policy. |
| Restore job `FAILED` on subnet/AZ | Subnet group not found in DR | Confirm `network.tf` created `fincorp-dr-db-subnets` in eu-central-1. |
| App `/readyz` still 503 | Security group / wrong host | App must run inside the DR VPC (SG allows 5432 from within VPC), and `DB_HOST` must be the new endpoint. |
