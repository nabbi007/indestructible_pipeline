#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Tear everything down to stop billing after the lab.
#
# Order matters:
#   1) Delete the DR-restored DB (created by AWS Backup, NOT tracked by Terraform).
#   2) Empty + let Terraform destroy the rest.
#
# Recovery points in the backup vaults are deleted by Terraform when it removes
# the vaults only if they're empty — so we also clear them first.
#
# Usage:  ./scripts/cleanup.sh
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
TF="terraform -chdir=terraform"

PRIMARY_REGION="$($TF output -raw primary_region 2>/dev/null || echo 'eu-west-1')"
DR_REGION="$($TF output -raw dr_region 2>/dev/null || echo 'eu-central-1')"
DR_RESTORED="$($TF output -raw primary_db_identifier 2>/dev/null || echo '')-dr-restored"
PRIMARY_VAULT="$($TF output -raw primary_backup_vault 2>/dev/null || echo '')"
DR_VAULT="$($TF output -raw dr_backup_vault 2>/dev/null || echo '')"

echo ">> Deleting DR-restored DB '${DR_RESTORED}' (if it exists) ..."
aws rds delete-db-instance --region "$DR_REGION" \
  --db-instance-identifier "$DR_RESTORED" \
  --skip-final-snapshot --delete-automated-backups --no-cli-pager 2>/dev/null \
  && echo "   delete requested" || echo "   not present, skipping"

clear_vault () {
  local vault="$1" region="$2"
  [[ -z "$vault" ]] && return 0
  echo ">> Clearing recovery points in vault '${vault}' (${region}) ..."
  for rp in $(aws backup list-recovery-points-by-backup-vault \
                --region "$region" --backup-vault-name "$vault" \
                --query 'RecoveryPoints[].RecoveryPointArn' --output text 2>/dev/null); do
    echo "   deleting ${rp}"
    aws backup delete-recovery-point --region "$region" \
      --backup-vault-name "$vault" --recovery-point-arn "$rp" 2>/dev/null || true
  done
}
clear_vault "$PRIMARY_VAULT" "$PRIMARY_REGION"
clear_vault "$DR_VAULT" "$DR_REGION"

echo ">> Running terraform destroy ..."
$TF destroy -auto-approve

echo ">> Cleanup complete."
