variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "environment" {
  description = "dev or prod. Prod requires HTTPS and at least two tasks."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "vpc_id" {
  description = "VPC for the load balancer and task security groups."
  type        = string
}

variable "public_subnet_ids" {
  description = "Subnets for the load balancer."
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "Subnets for the tasks. They get no public IP."
  type        = list(string)
}

variable "image" {
  description = "Container image URI, including the tag or digest."
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN of the ECR repository the image comes from. Scopes the pull permissions."
  type        = string
}

variable "container_port" {
  description = "Port the container listens on."
  type        = number
  default     = 8080
}

variable "cpu" {
  description = "Fargate task CPU units."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Fargate task memory in MiB."
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Number of running tasks."
  type        = number
  default     = 1

  validation {
    condition     = var.desired_count >= 1
    error_message = "desired_count must be at least 1."
  }
}

variable "certificate_arn" {
  description = "ACM certificate for the HTTPS listener. Null means plain HTTP, allowed in dev only."
  type        = string
  default     = null
}

variable "log_retention_days" {
  description = "Retention of the task log group."
  type        = number
  default     = 30
}

variable "db_host" {
  description = "Database hostname, passed to the container as DB_HOST."
  type        = string
}

variable "db_name" {
  description = "Database name, passed to the container as DB_NAME."
  type        = string
}

variable "db_secret_arn" {
  description = "Secrets Manager ARN of the database credentials. The execution role may read exactly this."
  type        = string
}

variable "bucket_arn" {
  description = "ARN of the S3 bucket the task may read and write."
  type        = string
}

variable "bucket_name" {
  description = "Name of that bucket, passed to the container as ASSETS_BUCKET."
  type        = string
}

variable "region" {
  description = "AWS region, used by the awslogs driver."
  type        = string
}
