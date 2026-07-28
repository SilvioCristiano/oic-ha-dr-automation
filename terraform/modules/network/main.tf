variable "compartment_ocid" { type = string }
variable "name" { type = string }
variable "vcn_cidr" { type = string }
resource "oci_core_vcn" "this" { compartment_id = var.compartment_ocid display_name = var.name cidr_blocks = [var.vcn_cidr] dns_label = replace(substr(var.name, 0, 15), "-", "") }
resource "oci_core_route_table" "private" { compartment_id = var.compartment_ocid vcn_id = oci_core_vcn.this.id display_name = "${var.name}-private-rt" }
resource "oci_core_network_security_group" "oic_private" { compartment_id = var.compartment_ocid vcn_id = oci_core_vcn.this.id display_name = "${var.name}-oic-private-nsg" }
resource "oci_core_network_security_group_security_rule" "egress_private" {
  network_security_group_id = oci_core_network_security_group.oic_private.id direction = "EGRESS" protocol = "all"
  destination = var.vcn_cidr destination_type = "CIDR_BLOCK" description = "Private OIC endpoint traffic within the VCN"
}
resource "oci_core_subnet" "private" { compartment_id = var.compartment_ocid vcn_id = oci_core_vcn.this.id cidr_block = cidrsubnet(var.vcn_cidr, 8, 10) display_name = "${var.name}-private" prohibit_public_ip_on_vnic = true route_table_id = oci_core_route_table.private.id dns_label = "oicprivate" }
output "vcn_id" { value = oci_core_vcn.this.id }
output "private_subnet_id" { value = oci_core_subnet.private.id }
output "oic_private_nsg_id" { value = oci_core_network_security_group.oic_private.id }
