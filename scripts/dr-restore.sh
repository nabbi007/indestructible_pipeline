#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# DR step 3 of 3 — RECOVER IN eu-central-1.
#
# Finds the latest recovery point in the DR vault, restores it as a new RDS
# instance in eu-central-1 (into the pre-built DR subnet group + security group),
# waits until it is available, prints the new endpoint, and reports the elapsed
# recovery time vs the 30-minute target.
#
# Usage:  ./scripts/dr-restore.sh
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
TF="terraform -chdir=terraform"

DR_REGION="$($TF output -raw dr_region)"
DR_VAULT="$($TF output -raw dr_backup_vault)"
BACKUP_ROLE="$($TF output -raw backup_role_arn)"
DR_SUBNET_GROUP="$($TF output -raw dr_db_subnet_group)"
DR_SG="$($TF output -raw dr_db_security_group_id)"
NEW_DB_ID="$($TF output -raw primary_db_identifier)-dr-restored"

echo ">> Finding the latest recovery point in DR vault '${DR_VAULT}' (${DR_REGION}) ..."
RP_ARN="$(aws backup list-recovery-points-by-backup-vault \
  --region "$DR_REGION" \
  --backup-vault-name "$DR_VAULT" \
  --query 'sort_by(RecoveryPoints,&CreationDate)[-1].RecoveryPointArn' \
  --output text)"

if [[ -z "$RP_ARN" || "$RP_ARN" == "None" ]]; then
  echo "No recovery point found in ${DR_VAULT}. Did you run dr-backup-now.sh first?"
  exit 1
fi
echo "   Using recovery point: ${RP_ARN}"

echo ">> Fetching the recovery point's restore metadata ..."
META="$(aws backup get-recovery-point-restore-metadata \
  --region "$DR_REGION" \
  --backup-vault-name "$DR_VAULT" \
  --recovery-point-arn "$RP_ARN" \
  --query RestoreMetadata --output json)"

# Override the region-specific bits: new identifier, DR subnet group + SG, and
# drop the original AZ (it doesn't exist in eu-central-1 — let the subnet group pick).
RESTORE_META="$(echo "$META" | jq \
  --arg id "$NEW_DB_ID" \
  --arg sng "$DR_SUBNET_GROUP" \
  --arg sg "$DR_SG" '
    .DBInstanceIdentifier = $id
    | .DBSubnetGroupName   = $sng
    | .VpcSecurityGroupIds = $sg
    | del(.AvailabilityZone)
  ')"

META_FILE="$(mktemp)"
echo "$RESTORE_META" > "$META_FILE"
echo "   Restore target identifier: ${NEW_DB_ID}"

echo ">> Starting restore job in ${DR_REGION} ..."
RESTORE_JOB_ID="$(aws backup start-restore-job \
  --region "$DR_REGION" \
  --recovery-point-arn "$RP_ARN" \
  --iam-role-arn "$BACKUP_ROLE" \
  --resource-type RDS \
  --metadata "file://${META_FILE}" \
  --query RestoreJobId --output text)"
echo "   Restore job: ${RESTORE_JOB_ID}"

echo "   Waiting for restore job to COMPLETE ..."
while true; do
  STATE="$(aws backup describe-restore-job --region "$DR_REGION" \
            --restore-job-id "$RESTORE_JOB_ID" --query Status --output text)"
  echo "     restore state: ${STATE}"
  case "$STATE" in
    COMPLETED) break ;;
    FAILED|ABORTED)
      MSG="$(aws backup describe-restore-job --region "$DR_REGION" --restore-job-id "$RESTORE_JOB_ID" --query StatusMessage --output text)"
      echo "Restore ${STATE}: ${MSG}"; exit 1 ;;
  esac
  sleep 20
done

echo "   Waiting for the restored RDS instance to become 'available' ..."
aws rds wait db-instance-available --region "$DR_REGION" --db-instance-identifier "$NEW_DB_ID"

ENDPOINT="$(aws rds describe-db-instances --region "$DR_REGION" \
  --db-instance-identifier "$NEW_DB_ID" \
  --query 'DBInstances[0].Endpoint.Address' --output text)"

echo ""
echo "############################################################"
echo "# RECOVERY COMPLETE in ${DR_REGION}"
echo "# New database: ${NEW_DB_ID}"
echo "# Endpoint:     ${ENDPOINT}:5432"
echo "############################################################"

if [[ -f .dr-disaster-started-at ]]; then
  START="$(cat .dr-disaster-started-at)"
  START_EPOCH="$(date -u -d "$START" +%s 2>/dev/null || python -c "import datetime;print(int(datetime.datetime.strptime('$START','%Y-%m-%dT%H:%M:%SZ').timestamp()))")"
  NOW_EPOCH="$(date -u +%s)"
  ELAPSED=$(( (NOW_EPOCH - START_EPOCH) / 60 ))
  echo ">> Recovery Time (RTO): ~${ELAPSED} minutes (target: 30)."
fi

echo ">> Repoint the app:  export DB_HOST=${ENDPOINT}  and restart it; /readyz should flip to 'ready'."
