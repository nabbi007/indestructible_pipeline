#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Manually start the pipeline (normally a push to the GitHub branch triggers it
# automatically). Useful for demos or re-running without a new commit.
#
#   ./scripts/trigger-pipeline.sh
# -----------------------------------------------------------------------------
set -euo pipefail
cd "$(dirname "$0")/.."
TF="terraform -chdir=terraform"

REGION="$($TF output -raw primary_region)"
PIPELINE="$($TF output -raw pipeline_name)"

EXEC_ID="$(aws codepipeline start-pipeline-execution \
  --name "$PIPELINE" --region "$REGION" \
  --query pipelineExecutionId --output text)"

echo ">> Started ${PIPELINE} execution: ${EXEC_ID}"
echo ">> Watch it in the CodePipeline console (${REGION})."
