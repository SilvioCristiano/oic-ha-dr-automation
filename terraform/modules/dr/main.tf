variable "primary_oic_ocid" { type = string }
variable "secondary_region" { type = string }
variable "dns_record_ocid" { type = string }
# Failover is an operational action, not a Terraform lifecycle event. See scripts/cli/failover.sh.
output "runbook_inputs" { value = { primary_oic_ocid = var.primary_oic_ocid, secondary_region = var.secondary_region, dns_record_ocid = var.dns_record_ocid } }
