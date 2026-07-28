#!/usr/bin/env bash
set -euo pipefail
: "${OIC_OCID:?Set OIC_OCID}"
oci integration integration-instance get --integration-instance-id "$OIC_OCID" --output table
