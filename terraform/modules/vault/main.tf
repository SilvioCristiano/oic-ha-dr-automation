variable "compartment_ocid" { type = string }
variable "name" { type = string }
resource "oci_kms_vault" "this" { compartment_id = var.compartment_ocid display_name = var.name vault_type = "DEFAULT" }
resource "oci_kms_key" "cert" { compartment_id = var.compartment_ocid display_name = "${var.name}-certificate-key" management_endpoint = oci_kms_vault.this.management_endpoint key_shape { algorithm = "AES" length = 32 } }
output "vault_id" { value = oci_kms_vault.this.id }
output "certificate_key_id" { value = oci_kms_key.cert.id }
