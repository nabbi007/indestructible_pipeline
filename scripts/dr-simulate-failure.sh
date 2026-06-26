#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# DR step 2 of 3 — SIMULATE THE DISASTER.
#
# Deletes the primary RDS instance in eu-west-1 with NO final snapshot, imitating
# a region/database loss. The only surviving copy of the data is the recovery
# point we already copied to eu-central-1 in step 1.
#
# !! DESTRUCTIVE !! Requires typing the DB identifier to confirm.
#
# Usage:  ./scripts/dr-simulate-failure.sh
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
TF="terraform -chdir=terraform"

PRIMARY_REGION="$($TF output -raw primary_region)"
DB_ID="$($TF output -raw primary_db_identifier)"

echo "############################################################"
echo "# DISASTER SIMULATION"
echo "# About to DELETE primary RDS '${DB_ID}' in ${PRIMARY_REGION}"
echo "# with NO final snapshot. This is irreversible."
echo "############################################################"
read -r -p "Type the DB identifier '${DB_ID}' to confirm: " CONFIRM
if [[ "$CONFIRM" != "$DB_ID" ]]; then
  echo "Confirmation did not match. Aborting (nothing deleted)."
  exit 1
fi

echo ">> Recording disaster start time (for RTO measurement):"
date -u +"%Y-%m-%dT%H:%M:%SZ" | tee .dr-disaster-started-at

echo ">> Deleting ${DB_ID} ..."
aws rds delete-db-instance \
  --region "$PRIMARY_REGION" \
  --db-instance-identifier "$DB_ID" \
  --skip-final-snapshot \
  --delete-automated-backups \
  --no-cli-pager >/dev/null

echo ">> Delete requested. The primary database is going away."
echo ">> Now run:  ./scripts/dr-restore.sh   to recover in eu-central-1."
