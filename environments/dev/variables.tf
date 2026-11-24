variable "environment" {
  description = "Environment name. Fixed to dev here."
  type        = string
  default     = "dev"
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-west-1"
}

variable "image" {
  description = "Container image URI with tag."
  type        = string
}

variable "ecr_repository_arn" {
  description = "ECR repository the image is pulled from."
  type        = string
}

variable "bucket_suffix" {
  description = "Appended to the bucket name to make it globally unique, for example your account ID."
  type        = string
}
