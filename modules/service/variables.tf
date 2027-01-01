variable "prefix" { type = string }
variable "region" { type = string }
variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "private_subnet_ids" { type = list(string) }
variable "container_image" { type = string }
variable "certificate_arn" { type = string }
variable "min_tasks" { type = number }
variable "max_tasks" { type = number }
variable "permissions_boundary_arn" { type = string }

variable "database" {
  type = object({
    host              = string
    name              = string
    secret_arn        = string
    security_group_id = string
  })
}
