variable "project_id" {
  description = "The Google Cloud Project ID where resources will be provisioned."
  type        = string
}

variable "region" {
  description = "The primary Google Cloud region for network and compute resources."
  type        = string
  default     = "asia-south1"
}

variable "zone" {
  description = "The primary Google Cloud zone for zonal GKE control plane and bastion resources."
  type        = string
  default     = "asia-south1-a"
}

variable "environment" {
  description = "Environment label applied to resources for FinOps cost tracking."
  type        = string
  default     = "dev"
}
