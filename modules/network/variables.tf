variable "name" {
  description = "Prefix for every resource name, for example stackforge-dev."
  type        = string
}

variable "cidr_block" {
  description = "CIDR of the VPC. Must be a /16 so the /20 subnets below fit."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr_block, 0)) && endswith(var.cidr_block, "/16")
    error_message = "cidr_block must be a valid IPv4 CIDR ending in /16."
  }
}

variable "azs" {
  description = "Availability zones to spread subnets over. One public and one private subnet per zone."
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2 && length(var.azs) <= 3
    error_message = "Use two or three availability zones."
  }
}

variable "single_nat_gateway" {
  description = "One shared NAT gateway (cheap, one zone is a single point of failure) instead of one per zone."
  type        = bool
  default     = true
}
