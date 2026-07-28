locals { tags = { environment = var.environment, system = "oic-gen3-ha-dr", managed_by = "terraform" } }

module "primary_network" {
  source = "../../modules/network"
  compartment_ocid = var.compartment_ocid name = "${var.environment}-oic-primary" vcn_cidr = var.primary_cidr
  providers = { oci = oci }
}
module "secondary_network" {
  source = "../../modules/network"
  compartment_ocid = var.compartment_ocid name = "${var.environment}-oic-secondary" vcn_cidr = var.secondary_cidr
  providers = { oci = oci.secondary }
}
module "vault" { source = "../../modules/vault" compartment_ocid = var.compartment_ocid name = "${var.environment}-oic" providers = { oci = oci } }
module "artifacts" { source = "../../modules/object-storage" compartment_ocid = var.compartment_ocid name = "${var.environment}-oic-artifacts" providers = { oci = oci } }
module "notifications" { source = "../../modules/notifications" compartment_ocid = var.compartment_ocid name = "${var.environment}-oic-alerts" email = var.notification_email providers = { oci = oci } }
module "primary_oic" {
  source = "../../modules/oic" compartment_ocid = var.compartment_ocid display_name = "${var.oic_display_name}-primary"
  message_packs = var.oic_message_packs allowed_cidrs = var.oic_allowed_cidrs custom_hostname = var.custom_hostname
  certificate_secret_ocid = var.certificate_secret_ocid dr_enabled = true network_endpoint_type = "PUBLIC"
  providers = { oci = oci }
}
module "secondary_oic" {
  count = var.dr_mode == "customer_managed" ? 1 : 0
  source = "../../modules/oic" compartment_ocid = var.compartment_ocid display_name = "${var.oic_display_name}-secondary"
  message_packs = var.oic_message_packs allowed_cidrs = var.oic_allowed_cidrs custom_hostname = var.custom_hostname
  certificate_secret_ocid = var.certificate_secret_ocid dr_enabled = false network_endpoint_type = "PUBLIC"
  providers = { oci = oci.secondary }
}
# Oracle-managed DR creates/attaches the paired standby. The data source exposes its OCID and role.
data "oci_integration_integration_instance" "primary" { integration_instance_id = module.primary_oic.id }
module "dns" {
  source = "../../modules/dns" compartment_ocid = var.compartment_ocid zone_name = var.dns_zone_name
  hostname = var.custom_hostname target = data.oci_integration_integration_instance.primary.custom_endpoint[0].alias
  providers = { oci = oci }
}
module "monitoring" { source = "../../modules/monitoring" compartment_ocid = var.compartment_ocid topic_id = module.notifications.topic_id oic_id = module.primary_oic.id alarm_queries = var.oic_alarm_queries providers = { oci = oci } }
module "dr" { source = "../../modules/dr" primary_oic_ocid = module.primary_oic.id secondary_region = var.secondary_region dns_record_ocid = module.dns.record_id providers = { oci = oci } }
