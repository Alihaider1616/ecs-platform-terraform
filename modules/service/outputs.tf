output "alb_dns_name" { value = aws_lb.this.dns_name }
output "alb_arn_suffix" { value = aws_lb.this.arn_suffix }
output "target_group_arn_suffix" { value = aws_lb_target_group.app.arn_suffix }
output "cluster_name" { value = aws_ecs_cluster.this.name }
output "assigns_public_ip" { value = aws_ecs_service.app.network_configuration[0].assign_public_ip }
output "http_action" { value = aws_lb_listener.http.default_action[0].type }
output "https_listener_count" { value = length(aws_lb_listener.https) }
