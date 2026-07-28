variable "compartment_ocid" { type = string }
variable "zone_name" { type = string }
variable "hostname" { type = string }
variable "target" { type = string }
resource "oci_dns_zone" "this" { compartment_id = var.compartment_ocid name = var.zone_name zone_type = "PRIMARY" }
resource "oci_dns_rrset" "custom_endpoint" {
  zone_name_or_id = oci_dns_zone.this.id
  domain          = var.hostname
  rtype           = "CNAME"
  items {
    domain = var.hostname
    rtype  = "CNAME"
    rdata  = var.target
    ttl    = 60
  }
}
output "record_id" { value = oci_dns_rrset.custom_endpoint.id }
