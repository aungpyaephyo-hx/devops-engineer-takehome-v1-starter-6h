output "vpc_id" {
  description = "VPC ID — useful for debugging connectivity"
  value       = aws_vpc.main.id
}

output "ecr_repository_url" {
  description = "ECR repository URL — your CI pushes images here"
  value       = aws_ecr_repository.service.repository_url
}

output "rds_endpoint" {
  description = "RDS endpoint — used to build DATABASE_URL"
  value       = aws_db_instance.main.endpoint
}

output "rds_password_secret_arn" {
  description = "Secrets Manager ARN for the RDS master password — referenced from the task definition `secrets:` block"
  value       = aws_secretsmanager_secret.db_password.arn
}

output "deploy_role_arn" {
  description = "IAM role ARN GitHub Actions OIDC trust assumes — put this in ci.yml as role-to-assume"
  value       = aws_iam_role.deploy.arn
}

output "log_group_name" {
  description = "CloudWatch log group for the ECS service — referenced from task-def logConfiguration"
  value       = aws_cloudwatch_log_group.service.name
}

output "alb_dns" {
  description = "Public DNS name of the ALB — service is reachable here"
  value       = aws_lb.main.dns_name
}

output "ecs_service_name" {
  description = "ECS service name — useful for `aws ecs update-service` calls in CI"
  value       = aws_ecs_service.service.name
}

output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.main.name
}
