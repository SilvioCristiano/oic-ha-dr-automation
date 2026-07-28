#!/usr/bin/env bash
set -euo pipefail
: "${INTEGRATION_API_URL:?Set INTEGRATION_API_URL}"; : "${OIC_OCID:?Set OIC_OCID}"
oci raw-request --target-uri "$INTEGRATION_API_URL/integrationInstances/$OIC_OCID" --request-type GET
