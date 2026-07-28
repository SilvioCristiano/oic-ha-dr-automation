variable "primary_region" { type = string }
variable "secondary_region" { type = string }
variable "tenancy_ocid" { type = string }
variable "compartment_ocid" { type = string }
variable "environment" { type = string default = "prod" }
variable "dns_zone_name" { type = string }
variable "custom_hostname" { type = string }
variable "primary_cidr" { type = string }
variable "secondary_cidr" { type = string }
variable "oic_display_name" { type = string }
variable "oic_message_packs" { type = number default = 1 }
variable "certificate_secret_ocid" { type = string sensitive = true }
variable "notification_email" { type = string }
variable "oic_allowed_cidrs" { type = list(string) default = [] }
