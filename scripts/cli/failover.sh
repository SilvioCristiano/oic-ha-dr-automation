#!/usr/bin/env bash
set -euo pipefail
: "${PRIMARY_OIC_OCID:?Set PRIMARY_OIC_OCID}"
: "${SECONDARY_OIC_OCID:?Set SECONDARY_OIC_OCID}"
: "${DNS_ZONE:?Set DNS_ZONE}"; : "${CUSTOM_HOSTNAME:?Set CUSTOM_HOSTNAME}"; : "${SECONDARY_CNAME:?Set SECONDARY_CNAME}"
# Validate the exact DR action/API and entitlement in a non-production tenancy first.
oci integration integration-instance get --integration-instance-id "$PRIMARY_OIC_OCID" --query 'data."lifecycle-state"'
# OCI DNS record update must be reviewed with change approval; preserve the previous CNAME for failback.
oci dns record rrset update --zone-name-or-id "$DNS_ZONE" --domain "$CUSTOM_HOSTNAME" --rtype CNAME --items "[{"domain":"$CUSTOM_HOSTNAME","rtype":"CNAME","rdata":"$SECONDARY_CNAME","ttl":60}]" --force
dig +short "$CUSTOM_HOSTNAME"
echo "DNS updated. Activate/promote the verified standby using the Oracle-supported DR action, then run application smoke tests."
