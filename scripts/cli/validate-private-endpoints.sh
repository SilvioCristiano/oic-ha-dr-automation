#!/usr/bin/env bash
set -euo pipefail
: "${PRIMARY_OIC_OCID:?Set PRIMARY_OIC_OCID}"; : "${SECONDARY_OIC_OCID:?Set SECONDARY_OIC_OCID}"
: "${PRIMARY_SUBNET_OCID:?Set PRIMARY_SUBNET_OCID}"; : "${SECONDARY_SUBNET_OCID:?Set SECONDARY_SUBNET_OCID}"

for subnet in "$PRIMARY_SUBNET_OCID" "$SECONDARY_SUBNET_OCID"; do
  oci network subnet get --subnet-id "$subnet" --query 'data.{name:"display-name",prohibit_public_ip_on_vnic:"prohibit-public-ip-on-vnic",route_table_id:"route-table-id"}' --output table
done
for instance in "$PRIMARY_OIC_OCID" "$SECONDARY_OIC_OCID"; do
  oci integration integration-instance get --integration-instance-id "$instance" --query 'data.{name:"display-name",state:"lifecycle-state",network:"network-endpoint-details"}' --output json
done
cat <<'EOF'
Verify in each OIC instance: Networking > Private endpoints contains the equivalent endpoint and is ACTIVE.
OIC private endpoints are configured per OIC instance; do not substitute a Resource Manager private endpoint.
EOF
