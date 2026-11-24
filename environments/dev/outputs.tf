output "url" {
  description = "Where the dev service answers. Plain HTTP, no certificate in dev."
  value       = "http://${module.service.alb_dns_name}"
}

output "bucket" {
  description = "Assets bucket name."
  value       = module.storage.bucket_id
}
