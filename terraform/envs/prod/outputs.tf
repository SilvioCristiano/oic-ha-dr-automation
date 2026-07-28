output "primary_oic_ocid" { value = module.primary_oic.id }
output "primary_oic_url" { value = module.primary_oic.url }
output "dns_record_ocid" { value = module.dns.record_id }
output "artifact_bucket" { value = module.artifacts.bucket_name }
output "notification_topic_ocid" { value = module.notifications.topic_id }
