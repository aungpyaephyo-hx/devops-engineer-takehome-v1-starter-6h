# GitHub OIDC provider + deploy role for CI.
#
# The OIDC provider lets GitHub Actions assume `aws_iam_role.deploy` without
# any long-lived AWS keys. The trust policy must scope WHO can assume the role
# via the `sub` claim, and WHAT they can do via the attached deploy policy.

data "tls_certificate" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# If you already have a GitHub OIDC provider in this AWS account (one per
# account is allowed), import it instead of creating a duplicate:
#   terraform import aws_iam_openid_connect_provider.github arn:aws:iam::<account>:oidc-provider/token.actions.githubusercontent.com
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.github.certificates[0].sha1_fingerprint]

  tags = { Name = "${var.name_prefix}-github-oidc" }
}

# The deploy role assumed by GitHub Actions via OIDC.
resource "aws_iam_role" "deploy" {
  name = "${var.name_prefix}-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            # Allow any branch on the configured fork to assume this role
            # so feature-branch CI runs can also do terraform plan + ECR push.
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_org}/${var.github_repo}:ref:refs/heads/*"
          }
        }
      }
    ]
  })

  tags = {
    Name            = "${var.name_prefix}-deploy"
    GithubRepo      = "${var.github_org}/${var.github_repo}"
    GithubDeployRef = var.github_deploy_ref
  }
}

# Inline deploy policy. Scoped per-resource where possible. Account-level for
# operations AWS requires at account scope (only ecr:GetAuthorizationToken).
resource "aws_iam_role_policy" "deploy" {
  name = "${var.name_prefix}-deploy"
  role = aws_iam_role.deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ECRAuthAccountLevel"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*" # ECR auth token is account-level only.
      },
      {
        Sid    = "ECRPushToServiceRepo"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:DescribeRepositories",
          "ecr:DescribeImages",
        ]
        Resource = aws_ecr_repository.service.arn
      },
      {
        Sid    = "ECSUpdateService"
        Effect = "Allow"
        Action = [
          "ecs:UpdateService",
          "ecs:DescribeServices",
          "ecs:DescribeTaskDefinition",
          "ecs:RegisterTaskDefinition",
        ]
        Resource = "*" # ECS doesn't support resource-level perms for RegisterTaskDefinition.
      },
      {
        Sid    = "PassExecutionRolesToECS"
        Effect = "Allow"
        Action = ["iam:PassRole"]
        Resource = [
          aws_iam_role.task.arn,
          aws_iam_role.task_execution.arn,
        ]
        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ecs-tasks.amazonaws.com"
          }
        }
      },
      {
        Sid      = "CloudWatchLogsForDebugging"
        Effect   = "Allow"
        Action   = ["logs:GetLogEvents", "logs:DescribeLogStreams"]
        Resource = "${aws_cloudwatch_log_group.service.arn}:*"
      },
    ]
  })
}
