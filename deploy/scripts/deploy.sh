#!/bin/bash
# AfterInstall hook: pull the immutable images and (re)start the compose stack.
#
# Inputs:
#   deploy/images.env       written by the build (API_IMAGE, WEB_IMAGE = SHA tags)
#   SSM /fincorp/app/env     non-secret runtime config (DB_HOST, DB_NAME, ...)
#   SSM /fincorp/db/password the DB password (SecureString)
set -euxo pipefail
cd /opt/fincorp

# Region from instance metadata (IMDSv2).
TOKEN="$(curl -sS -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 120')"
REGION="$(curl -sS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/region)"

# Which immutable images to run (produced by the build).
# shellcheck disable=SC1091
source deploy/images.env   # exports API_IMAGE and WEB_IMAGE

# Authenticate Docker to ECR.
REGISTRY="$(echo "$API_IMAGE" | cut -d/ -f1)"
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"

# Runtime config: non-secret env + the DB password, both from SSM.
APP_ENV="$(aws ssm get-parameter --name /fincorp/app/env --region "$REGION" --query Parameter.Value --output text)"
DB_PASSWORD="$(aws ssm get-parameter --name /fincorp/db/password --with-decryption --region "$REGION" --query Parameter.Value --output text)"

# Compose reads everything from this .env.
{
  echo "API_IMAGE=$API_IMAGE"
  echo "WEB_IMAGE=$WEB_IMAGE"
  echo "$APP_ENV"
  echo "DB_PASSWORD=$DB_PASSWORD"
} > .env
chmod 600 .env

docker compose pull
docker compose up -d --remove-orphans
docker image prune -f || true
