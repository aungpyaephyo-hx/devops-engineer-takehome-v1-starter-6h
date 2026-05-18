# `infra/` — per-file orientation

| File | What it ships |
| ---- | ------------- |
| `versions.tf` | Provider locks (`aws ~> 5.0`, `random`, `tls`), `default_tags` |
| `variables.tf` | `region`, `name_prefix`, `github_org`, `github_repo`, `rds_instance_class`, `log_retention_days` |
| `backend.tf` | S3 + DynamoDB backend stub (commented out — uncomment if you want remote state) |
| `network.tf` | VPC, 2-AZ public/private subnets, NAT gateway, route tables, ALB security group |
| `database.tf` | RDS Postgres 16, KMS-encrypted storage, subnet group, parameter group with `force_ssl=1`, Secrets Manager secret for the master password |
| `ecr.tf` | ECR repository, `IMMUTABLE` tags, scan-on-push, AES256 encryption, lifecycle policy |
| `iam.tf` | GitHub OIDC provider, deploy role with branch-scoped trust policy, inline deploy policy scoped per resource |
| `observability.tf` | CloudWatch log group, KMS key for log encryption, SNS topic for alarms, ALB 5xx > 5/5min alarm |
| `compute.tf` | ECS Fargate cluster, task definition (with `secrets:` block resolving DATABASE_PASSWORD from Secrets Manager), task role, execution role, internet-facing ALB with TLS 1.3 listener + HTTP→HTTPS redirect, target group, security groups |
| `outputs.tf` | ALB DNS, ECR URL, RDS endpoint, deploy role ARN, log group, ECS service/cluster names |

## How the pieces fit

```
internet → ALB (public) → ECS task (private) → RDS (private)
                              ↓                    ↑
                       CloudWatch Logs       Secrets Manager
                              ↓
                          SNS alarm
```

`compute.tf` references resources from every other file:
- `aws_subnet.public[*]` (network.tf) → `aws_lb.main`
- `aws_subnet.private[*]` (network.tf) → `aws_ecs_service.service.network_configuration`
- `aws_security_group.alb` (network.tf) → `aws_security_group.task` ingress source
- `aws_kms_key.rds` (database.tf) → `aws_iam_role_policy.task_execution_secrets`
- `aws_secretsmanager_secret.db_password` (database.tf) → `aws_ecs_task_definition.service.container_definitions.secrets`
- `aws_cloudwatch_log_group.service` (observability.tf) → `aws_ecs_task_definition.service.container_definitions.logConfiguration`
- `aws_ecr_repository.service` (ecr.tf) → `aws_ecs_task_definition.service.container_definitions.image`

## Things the 6h tier explicitly does NOT ship (call these out in `RUNBOOK.md` Section 7 as known gaps)

- AWS Config + GuardDuty + Security Hub + CloudTrail (senior `DevSecOps Lead` brief covers these).
- WAFv2 on the ALB.
- ALB access logs S3 bucket.
- `cosign` image signing + `syft` SBOM in the build pipeline.
- A second alarm beyond ALB 5xx (ECS task failure, RDS CPU, etc.).
- Real ACM cert (we use a `data` source placeholder; production would create the cert + DNS validation).
- A `backup.sh` / `restore.sh` pair with a tested restore.

## Things to read closely

Reading the entire `infra/` end to end is part of the take-home. The rubric grades whether you noticed:

1. The OIDC trust policy `sub` claim — does it match "branch-pinned" per the brief?
2. The deploy policy actions — are any of them wildcarded in a way that isn't account-level necessity?
3. The task-execution role — does it actually scope `secretsmanager:GetSecretValue` and `kms:Decrypt` to the right ARNs?
4. The `lifecycle.ignore_changes = [task_definition]` on `aws_ecs_service.service` — why is it there, and what surprise does it create?
5. The `data "aws_acm_certificate" "alb"` lookup — is that going to break a `terraform plan` against a fresh AWS account? How would you fix it for production?
