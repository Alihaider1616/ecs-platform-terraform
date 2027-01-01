output "role_arns" {
  description = "Roles used by the workflows."
  value       = { for key, role in aws_iam_role.github : key => role.arn }
}

output "subjects" {
  description = "The exact sub claim each role accepts."
  value       = { for key, claims in local.trust : key => claims.sub }
}
