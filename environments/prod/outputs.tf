output "url" {
  description = "ALB address, served over HTTPS. Point your domain at it with a CNAME; the certificate matches the domain, not this name."
  value       = "https://${module.service.alb_dns_name}"
}

output "bucket" {
  description = "Assets bucket name."
  value       = module.storage.bucket_id
}
