variable "compartment_ocid" { type = string }
variable "topic_id" { type = string }
variable "oic_id" { type = string }
# Metric namespace/dimensions must be confirmed in the target tenancy before enabling alarms.
resource "oci_monitoring_alarm" "oic_unavailable" {
  compartment_id = var.compartment_ocid display_name = "oic-instance-unavailable" namespace = "oci_integration"
  query = "IntegrationInstanceHealth[5m]{resourceId = '${var.oic_id}'}.max() < 1" severity = "CRITICAL"
  destinations = [var.topic_id] is_enabled = true metric_compartment_id = var.compartment_ocid
}
