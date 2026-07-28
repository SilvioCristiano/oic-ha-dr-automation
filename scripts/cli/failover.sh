#!/usr/bin/env bash
set -euo pipefail
: "${PRIMARY_OIC_OCID:?Set PRIMARY_OIC_OCID}"
: "${SECONDARY_OIC_OCID:?Set SECONDARY_OIC_OCID}"
: "${DNS_ZONE:?Set DNS_ZONE}"; : "${CUSTOM_HOSTNAME:?Set CUSTOM_HOSTNAME}"; : "${SECONDARY_CNAME:?Set SECONDARY_CNAME}"
# Validate the exact DR action/API and entitlement in a non-production tenancy first.
oci integration integration-instance get --integration-instance-id "$PRIMARY_OIC_OCID" --query 'data."lifecycle-state"'
# OCI DNS record update must be reviewed with change approval; preserve the previous CNAME for failback.
dns_items=$(printf '[{"domain":"%s","rtype":"CNAME","rdata":"%s","ttl":60}]' "$CUSTOM_HOSTNAME" "$SECONDARY_CNAME")
oci dns record rrset update --zone-name-or-id "$DNS_ZONE" --domain "$CUSTOM_HOSTNAME" --rtype CNAME --items "$dns_items" --force
dig +short "$CUSTOM_HOSTNAME"
echo "DNS updated. Activate/promote the verified standby using the Oracle-supported DR action, then run application smoke tests."
