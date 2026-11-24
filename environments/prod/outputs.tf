output "url" {
  description = "Where the prod service answers, over HTTPS."
  value       = "https://${module.service.alb_dns_name}"
}

output "bucket" {
  description = "Assets bucket name."
  value       = module.storage.bucket_id
}
