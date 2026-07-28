variable "compartment_ocid" { type = string }
variable "name" { type = string }
variable "email" { type = string }
resource "oci_ons_notification_topic" "this" { compartment_id = var.compartment_ocid name = var.name }
resource "oci_ons_subscription" "email" { topic_id = oci_ons_notification_topic.this.id protocol = "EMAIL" endpoint = var.email }
output "topic_id" { value = oci_ons_notification_topic.this.id }
