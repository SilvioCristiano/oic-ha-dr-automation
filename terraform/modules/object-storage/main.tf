variable "compartment_ocid" { type = string }
variable "name" { type = string }
data "oci_objectstorage_namespace" "this" { compartment_id = var.compartment_ocid }
resource "oci_objectstorage_bucket" "this" { compartment_id = var.compartment_ocid namespace = data.oci_objectstorage_namespace.this.namespace name = var.name access_type = "NoPublicAccess" versioning = "Enabled" }
output "bucket_name" { value = oci_objectstorage_bucket.this.name }
