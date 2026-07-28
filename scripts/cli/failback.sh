#!/usr/bin/env bash
set -euo pipefail
: "${PRIMARY_OIC_OCID:?Set PRIMARY_OIC_OCID}"
: "${DNS_ZONE:?Set DNS_ZONE}"; : "${CUSTOM_HOSTNAME:?Set CUSTOM_HOSTNAME}"; : "${PRIMARY_CNAME:?Set PRIMARY_CNAME}"

oci integration integration-instance get --integration-instance-id "$PRIMARY_OIC_OCID" --query 'data."lifecycle-state"'
dns_items=$(printf '[{"domain":"%s","rtype":"CNAME","rdata":"%s","ttl":60}]' "$CUSTOM_HOSTNAME" "$PRIMARY_CNAME")
oci dns record rrset update --zone-name-or-id "$DNS_ZONE" --domain "$CUSTOM_HOSTNAME" --rtype CNAME --items "$dns_items" --force
dig +short "$CUSTOM_HOSTNAME"
echo "DNS restored to the primary target. Complete the approved failback checklist before reactivating schedules/polling."
