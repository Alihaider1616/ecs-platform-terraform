variable "region" {
  description = "AWS region the pipeline may deploy into."
  type        = string
  default     = "eu-central-1"
}

variable "name" {
  description = "Project name, same as in bootstrap/."
  type        = string
  default     = "notes"
}

variable "environment" {
  description = "Environment to deploy. Also the name of the GitHub environment that asks for approval."
  type        = string
  default     = "dev"
}

variable "state_key" {
  description = "State file of the main stack, same as in backend.hcl."
  type        = string
  default     = "ecs-platform/dev.tfstate"
}

variable "github_subject" {
  description = "Start of the sub claim GitHub sends for this repository: repo:OWNER@OWNER_ID/REPO@REPO_ID."
  type        = string

  # Repositories created before 15 July 2026 may still send repo:OWNER/REPO.
  validation {
    condition     = can(regex("^repo:[^/:*?]+/[^/:*?]+$", var.github_subject))
    error_message = "Use repo:OWNER@OWNER_ID/REPO@REPO_ID, without wildcards."
  }
}

variable "create_oidc_provider" {
  description = "Set to false if the AWS account already has the GitHub provider. An account can hold only one."
  type        = bool
  default     = true
}
