#!/bin/bash
# ApplicationStop hook: bring down the previous stack (runs from the PREVIOUS
# revision; skipped on the very first deploy when there is none).
set -uxo pipefail
if [ -f /opt/fincorp/docker-compose.yml ]; then
  cd /opt/fincorp
  docker compose down --remove-orphans || true
fi
exit 0
