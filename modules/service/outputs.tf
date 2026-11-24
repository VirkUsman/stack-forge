output "alb_dns_name" {
  description = "DNS name of the load balancer."
  value       = aws_lb.this.dns_name
}

output "task_security_group_id" {
  description = "Security group of the tasks. The database allows this one in."
  value       = aws_security_group.tasks.id
}

output "cluster_name" {
  description = "ECS cluster name."
  value       = aws_ecs_cluster.this.name
}

output "service_name" {
  description = "ECS service name."
  value       = aws_ecs_service.this.name
}

output "desired_count" {
  description = "Number of tasks the service keeps running."
  value       = aws_ecs_service.this.desired_count
}

output "https_enabled" {
  description = "True when the load balancer has an HTTPS listener."
  value       = length(aws_lb_listener.https) == 1
}
