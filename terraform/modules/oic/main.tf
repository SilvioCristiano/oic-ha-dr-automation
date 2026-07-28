variable "compartment_ocid" { type = string }
variable "display_name" { type = string }
variable "message_packs" { type = number }
variable "allowed_cidrs" { type = list(string) }
variable "custom_hostname" { type = string }
variable "certificate_secret_ocid" { type = string sensitive = true }
variable "dr_enabled" { type = bool }
variable "network_endpoint_type" { type = string default = "PUBLIC" }
# For Oracle-managed DR, creating this instance with dr_enabled=true provisions the supported paired DR topology.
resource "oci_integration_integration_instance" "this" {
  compartment_id = var.compartment_ocid display_name = var.display_name integration_instance_type = "ENTERPRISEX"
  is_byol = false message_packs = var.message_packs is_disaster_recovery_enabled = var.dr_enabled
  network_endpoint_details { network_endpoint_type = var.network_endpoint_type allowlisted_http_ips = var.allowed_cidrs }
  custom_endpoint { hostname = var.custom_hostname certificate_secret_id = var.certificate_secret_ocid }
}
output "id" { value = oci_integration_integration_instance.this.id }
output "url" { value = oci_integration_integration_instance.this.instance_url }
