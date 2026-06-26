#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# DR step 1 of 3 (DEMO accelerator).
#
# The Terraform backup PLAN runs daily and auto-copies to eu-central-1. For a live
# walkthrough you can't wait for the 05:00 UTC schedule, so this script does the
# same two actions on demand, right now:
#     1) start an on-demand backup of the primary RDS  -> primary vault (eu-west-1)
#     2) copy that recovery point                       -> DR vault    (eu-central-1)
#
# Result: a restorable recovery point sitting safely in eu-central-1, exactly like
# the scheduled plan would produce.
#
# Usage:  ./scripts/dr-backup-now.sh
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
TF="terraform -chdir=terraform"

PRIMARY_REGION="$($TF output -raw primary_region)"
DR_REGION="$($TF output -raw dr_region)"

RDS_ARN="$($TF output -raw primary_db_arn)"
PRIMARY_VAULT="$($TF output -raw primary_backup_vault)"
DR_VAULT="$($TF output -raw dr_backup_vault)"
BACKUP_ROLE="$($TF output -raw backup_role_arn)"
DR_VAULT_ARN="arn:aws:backup:${DR_REGION}:$(aws sts get-caller-identity --query Account --output text):backup-vault:${DR_VAULT}"

echo ">> [1/2] Starting on-demand backup of ${RDS_ARN}"
BACKUP_JOB_ID="$(aws backup start-backup-job \
  --region "$PRIMARY_REGION" \
  --backup-vault-name "$PRIMARY_VAULT" \
  --resource-arn "$RDS_ARN" \
  --iam-role-arn "$BACKUP_ROLE" \
  --lifecycle DeleteAfterDays=7 \
  --query BackupJobId --output text)"
echo "   Backup job: ${BACKUP_JOB_ID}"

echo "   Waiting for backup to COMPLETE (RDS snapshot, a few minutes) ..."
while true; do
  STATE="$(aws backup describe-backup-job --region "$PRIMARY_REGION" \
            --backup-job-id "$BACKUP_JOB_ID" --query State --output text)"
  echo "     backup state: ${STATE}"
  case "$STATE" in
    COMPLETED) break ;;
    FAILED|ABORTED|EXPIRED) echo "Backup job ${STATE}. Aborting."; exit 1 ;;
  esac
  sleep 20
done

RP_ARN="$(aws backup describe-backup-job --region "$PRIMARY_REGION" \
           --backup-job-id "$BACKUP_JOB_ID" --query RecoveryPointArn --output text)"
echo "   Recovery point (primary): ${RP_ARN}"

echo ">> [2/2] Copying recovery point to DR vault in ${DR_REGION}"
COPY_JOB_ID="$(aws backup start-copy-job \
  --region "$PRIMARY_REGION" \
  --recovery-point-arn "$RP_ARN" \
  --source-backup-vault-name "$PRIMARY_VAULT" \
  --destination-backup-vault-arn "$DR_VAULT_ARN" \
  --iam-role-arn "$BACKUP_ROLE" \
  --lifecycle DeleteAfterDays=7 \
  --query CopyJobId --output text)"
echo "   Copy job: ${COPY_JOB_ID}"

echo "   Waiting for cross-region copy to COMPLETE ..."
while true; do
  STATE="$(aws backup describe-copy-job --region "$PRIMARY_REGION" \
            --copy-job-id "$COPY_JOB_ID" --query CopyJob.State --output text)"
  echo "     copy state: ${STATE}"
  case "$STATE" in
    COMPLETED) break ;;
    FAILED) echo "Copy job FAILED. Aborting."; exit 1 ;;
  esac
  sleep 20
done

echo ""
echo ">> DONE. A recovery point now exists in ${DR_REGION} vault '${DR_VAULT}'."
echo ">> Verify:  aws backup list-recovery-points-by-backup-vault --backup-vault-name ${DR_VAULT} --region ${DR_REGION}"
