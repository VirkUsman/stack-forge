variable "environment" {
  description = "Environment name. Fixed to prod here."
  type        = string
  default     = "prod"
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-west-1"
}

variable "image" {
  description = "Container image URI with tag. Use a tag or digest, never latest."
  type        = string

  validation {
    condition     = !endswith(var.image, ":latest") && can(regex("[:@]", var.image))
    error_message = "Prod images must be pinned to a tag or digest, not latest."
  }
}

variable "ecr_repository_arn" {
  description = "ECR repository the image is pulled from."
  type        = string
}

variable "bucket_suffix" {
  description = "Appended to the bucket name to make it globally unique, for example your account ID."
  type        = string
}

variable "certificate_arn" {
  description = "ACM certificate for the HTTPS listener."
  type        = string
}
