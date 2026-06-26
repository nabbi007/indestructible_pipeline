#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# DR step 4 — repoint the running app at the RECOVERED database.
#
# Updates the app's runtime config in SSM (DB_HOST -> the restored eu-central-1
# endpoint) and re-runs the pipeline, which redeploys the stack via CodeDeploy
# with the new DB host.
#
#   ./scripts/dr-repoint.sh <restored-db-endpoint>
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
TF="terraform -chdir=terraform"

NEW_HOST="${1:?usage: dr-repoint.sh <restored-db-endpoint>}"

REGION="$($TF output -raw primary_region)"
PARAM="$($TF output -raw app_env_ssm_parameter)"
PIPELINE="$($TF output -raw pipeline_name)"
DBNAME="$($TF output -raw db_name)"
DBUSER="$($TF output -raw db_username)"

echo ">> Updating ${PARAM}: DB_HOST=${NEW_HOST}"
VALUE="$(printf 'DB_HOST=%s\nDB_NAME=%s\nDB_USER=%s\nDEPLOY_REGION=%s' "$NEW_HOST" "$DBNAME" "$DBUSER" "$REGION")"
aws ssm put-parameter --name "$PARAM" --type String --overwrite \
  --value "$VALUE" --region "$REGION" >/dev/null

echo ">> Re-running pipeline to redeploy with the new DB host ..."
aws codepipeline start-pipeline-execution --name "$PIPELINE" --region "$REGION" \
  --query pipelineExecutionId --output text

echo ">> Once deployed, the dashboard's database card should return to 'Ready'."
