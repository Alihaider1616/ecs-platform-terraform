output "url" {
  description = "Load balancer address. With HTTPS, point your own domain at it instead."
  value       = "${var.certificate_arn == null ? "http" : "https"}://${module.service.alb_dns_name}"
}

output "cluster_name" {
  description = "ECS cluster name."
  value       = module.service.cluster_name
}
