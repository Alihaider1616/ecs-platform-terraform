variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "eu-central-1"
}

variable "name" {
  description = "Short project name, used in resource names."
  type        = string
  default     = "notes"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,11}$", var.name))
    error_message = "Use 2 to 12 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Use dev, stage or prod."
  }
}

variable "vpc_cidr" {
  description = "VPC address range. A /16 is split into /20 subnets."
  type        = string
  default     = "10.40.0.0/16"
}

variable "az_count" {
  description = "Number of availability zones."
  type        = number
  default     = 2

  validation {
    condition     = contains([2, 3], var.az_count)
    error_message = "Use 2 or 3. The load balancer needs at least two."
  }
}

variable "nat_per_az" {
  description = "One NAT gateway per zone (true) or one shared gateway (false, cheaper)."
  type        = bool
  default     = false
}

variable "container_image" {
  description = "Full image reference in ECR, including the tag."
  type        = string
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. Without it, the site is plain HTTP and only fit for a demo."
  type        = string
  default     = null
}

variable "min_tasks" {
  description = "Lowest number of running tasks."
  type        = number
  default     = 2
}

variable "max_tasks" {
  description = "Highest number of running tasks."
  type        = number
  default     = 6
}

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_multi_az" {
  description = "Keep a standby database in another zone."
  type        = bool
  default     = false
}

variable "protect_data" {
  description = "Block database deletion and take a final snapshot. Set to false only for throwaway demos."
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Address that receives alarms. AWS sends a confirmation email first."
  type        = string
  default     = null
}

variable "permissions_boundary_arn" {
  description = "Upper limit for the app's IAM roles. Required when GitHub Actions deploys, see pipeline/."
  type        = string
  default     = null
}
