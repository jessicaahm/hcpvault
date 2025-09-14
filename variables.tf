variable "region" {
  description = "The AWS region to create resources in."
  type        = string
  default     = "us-east-2"
  
  validation {
    condition = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.region))
    error_message = "Region must be a valid AWS region format (e.g., us-east-1, eu-west-2)."
  }
}

variable "azure_region" {
  description = "The Azure region to create resources in."
  type        = string
  default     = "Central US"
  
  validation {
    condition = can(regex("^[a-zA-Z ]+$", var.azure_region))
    error_message = "Region must be a valid Azure region format (e.g., East US, West Europe)."
  }
}

variable "vpn_shared_key" {
  description = "Pre-shared key for VPN connection between AWS and Azure"
  type        = string
  sensitive   = true # This ensures the value won't be shown in logs
}

