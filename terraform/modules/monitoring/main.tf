variable "compartment_ocid" { type = string }
variable "topic_id" { type = string }
variable "oic_id" { type = string }
variable "alarm_queries" { type = map(string) default = {} }
# Metric namespace/dimensions must be confirmed in the target tenancy before enabling alarms.
resource "oci_monitoring_alarm" "oic_unavailable" {
  compartment_id = var.compartment_ocid display_name = "oic-instance-unavailable" namespace = "oci_integration"
  query = "IntegrationInstanceHealth[5m]{resourceId = '${var.oic_id}'}.max() < 1" severity = "CRITICAL"
  destinations = [var.topic_id] is_enabled = true metric_compartment_id = var.compartment_ocid
}
resource "oci_monitoring_alarm" "oic_operational" {
  for_each = var.alarm_queries
  compartment_id = var.compartment_ocid display_name = "oic-${each.key}" namespace = "oci_integration"
  query = each.value severity = "WARNING" destinations = [var.topic_id] is_enabled = true metric_compartment_id = var.compartment_ocid
}
resource "oci_logging_log_group" "oic" { compartment_id = var.compartment_ocid display_name = "oic-operational-logs" description = "Central log group for OIC HA/DR operations" }
output "log_group_id" { value = oci_logging_log_group.oic.id }
