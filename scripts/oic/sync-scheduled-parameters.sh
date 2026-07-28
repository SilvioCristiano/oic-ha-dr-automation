#!/usr/bin/env bash
set -euo pipefail
: "${PRIMARY_SCHEDULE_URL:?Set primary scheduled-integration API URL}"
: "${SECONDARY_SCHEDULE_URL:?Set secondary scheduled-integration API URL}"
: "${OIC_ACCESS_TOKEN:?Inject an OAuth token from the CI/CD secret store}"

payload=$(curl --fail-with-body --silent --show-error -H "Authorization: Bearer $OIC_ACCESS_TOKEN" "$PRIMARY_SCHEDULE_URL")
curl --fail-with-body --silent --show-error -X PATCH -H "Authorization: Bearer $OIC_ACCESS_TOKEN" -H "Content-Type: application/json" --data "$payload" "$SECONDARY_SCHEDULE_URL"
echo "Scheduled parameters synchronized. Review values after a failover to prevent reprocessing."
