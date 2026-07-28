#!/usr/bin/env bash
set -euo pipefail
: "${OIC_EXPORT_URL:?Set the approved OIC export endpoint URL}"
: "${OIC_IMPORT_URL:?Set the approved OIC import endpoint URL}"
: "${OIC_ACCESS_TOKEN:?Inject an OAuth token from the CI/CD secret store}"
: "${ARTIFACT_FILE:=/tmp/oic-metadata.zip}"

curl --fail-with-body --silent --show-error -H "Authorization: Bearer $OIC_ACCESS_TOKEN" -o "$ARTIFACT_FILE" "$OIC_EXPORT_URL"
curl --fail-with-body --silent --show-error -H "Authorization: Bearer $OIC_ACCESS_TOKEN" -H "Content-Type: application/zip" --data-binary "@$ARTIFACT_FILE" "$OIC_IMPORT_URL"
echo "Metadata synchronization completed; validate integrations and connections in the standby instance."
