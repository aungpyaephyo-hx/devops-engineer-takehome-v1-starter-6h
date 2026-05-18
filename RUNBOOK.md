# RUNBOOK.md — messages-service on AWS

> A teammate could follow this at 2 AM. Sections 1–4 ship with the starter. **You complete Sections 5–7.**

## 1. Topology

```mermaid
flowchart LR
    user[Internet] --> alb[ALB<br/>public subnets<br/>TLS 1.3]
    alb -->|target group| svc[ECS Fargate task<br/>private subnets<br/>port 8080]
    svc --> rds[(RDS Postgres 16<br/>private subnets<br/>encrypted at rest)]
    svc --> sm[Secrets Manager<br/>DATABASE_PASSWORD]
    svc -.logs.-> cw[CloudWatch Logs<br/>KMS-encrypted]
    cw --> alarm{5xx > 5/5min}
    alarm -->|alert| sns[SNS topic]
    sns -.email.-> oncall[on-call]

    ci[GitHub Actions<br/>main branch] -->|OIDC| deployrole[IAM deploy role]
    deployrole -->|push image| ecr[ECR<br/>IMMUTABLE tags<br/>scan-on-push]
    deployrole -->|update service| svc
```

## 2. Quick ops commands

```bash
# Inspect the running service
aws ecs describe-services --cluster dout-cluster --services dout-service
aws ecs list-tasks --cluster dout-cluster --service-name dout-service

# Tail logs
aws logs tail /ecs/dout/service --follow --since 10m

# Inspect the deploy role's trust policy and inline policy
aws iam get-role --role-name dout-deploy --query 'Role.AssumeRolePolicyDocument'
aws iam get-role-policy --role-name dout-deploy --policy-name dout-deploy

# Read the latest task definition revision
aws ecs describe-task-definition --task-definition dout-service \
  --query 'taskDefinition.containerDefinitions[0]'

# Manually rotate the RDS password (escape hatch)
aws secretsmanager update-secret \
  --secret-id dout/rds/master-password \
  --secret-string "$(openssl rand -base64 32)"
# … then `aws ecs update-service --force-new-deployment` to refresh the task.
```

## 3. Controls (folded in — no separate SECURITY.md at this tier)

| Control | Surface | Where |
| --- | --- | --- |
| IAM least-privilege for CI | OIDC + scoped inline policy on deploy role | `infra/iam.tf` |
| No long-lived AWS keys | OIDC `assumeRoleWithWebIdentity` only | `infra/iam.tf`, `.github/workflows/ci.yml` |
| Secrets at rest | Secrets Manager + RDS KMS encryption | `infra/database.tf`, `infra/observability.tf` |
| Secrets in transit | RDS `force_ssl=1`; ALB TLS 1.3; HTTP→HTTPS redirect | `infra/database.tf`, `infra/compute.tf` |
| Container hardening | Multi-stage build, non-root user, HEALTHCHECK | `service/<lang>/Dockerfile` |
| Image immutability | `IMMUTABLE` tags + scan-on-push | `infra/ecr.tf` |
| Network segmentation | Private subnets for task + RDS; SG ingress from ALB SG only; SG ingress to RDS from task SG only | `infra/network.tf`, `infra/compute.tf` |
| Observability | Structured JSON logs; CloudWatch log group with KMS; ALB 5xx alarm → SNS | `service/`, `infra/observability.tf` |
| Supply chain (CI) | Trivy image scan, gitleaks secret scan, terraform fmt + validate + tflint | `.github/workflows/ci.yml` |

## 4. Deploy paths

**Code change → ECR push → ECS update:**
1. PR opened → CI runs lint + test + Docker build + Trivy + gitleaks + terraform fmt/validate/tflint.
2. PR merged to `main` → CI re-runs all of the above + pushes image to ECR tagged with `${{ github.sha }}`.
3. Operator pulls down the digest and updates the task-definition revision out-of-band (the Terraform `aws_ecs_service.service` has `ignore_changes = [task_definition]` so this doesn't fight Terraform).

**Terraform change → apply:**
1. PR opened → CI runs `terraform fmt -check + terraform validate + tflint`.
2. Reviewer pulls the branch locally → `make plan` → reads plan, comments on PR.
3. PR merged → reviewer runs `make apply` from their workstation (or a manual GHA workflow_dispatch — out of scope at this tier).

## 5. Incident playbook — pick ONE and complete

> **Pick one of:**
> - **(A) ECS service in PROVISIONING but tasks never become healthy** — most common; usually an IAM, secret, or healthcheck issue.
> - **(B) ALB 5xx alarm fires** — service throwing 500s; need to triage app vs infra.
> - **(C) DATABASE_PASSWORD rotation needed** — discovered the secret was logged or leaked.

**The one I picked:** (A) / (B) / (C)

### Detect

[Concrete first signal — what alert fires? what URL goes red? what value in which dashboard?]

### Triage

[Specific commands to figure out what's broken. Use the commands from Section 2 + `aws` CLI. Be specific — name the exact `--service`/`--cluster` flag values, not placeholders.]

### Mitigate

[Concrete steps to stop the bleeding — rollback the task definition, scale to 0, force-redeploy, rotate the secret, whatever applies.]

### Root cause

[How you'd find the root cause AFTER the bleeding has stopped — what logs to grep, what dashboards to read, what timeline to build.]

### Prevent

[What change to the code, the CI, or the infra would prevent this from happening again. Link to a concrete file:line that needs to change.]

---

## 6. Backup and restore

### Backup status today

- RDS automatic backups: retention = 7 days (set in `infra/database.tf:backup_retention_period`).
- Manual snapshot before any destructive operation: `aws rds create-db-snapshot --db-instance-identifier dout-pg --db-snapshot-identifier dout-pg-pre-<reason>-$(date +%Y%m%d-%H%M)`.
- ECR images: lifecycle keeps last 20 tagged images + expires untagged after 7 days.

### Restore from a snapshot

[Concrete `aws rds restore-db-instance-from-db-snapshot` invocation, with the exact identifier shape your runbook reader should expect.]

### What we tested

[Did you actually run any of this locally with the docker-compose Postgres? If yes, paste the command + output. If no, say so honestly.]

---

## 7. Repo handoff notes

> The next engineer on the seat needs to know:

- **What works today:** [what is shipped and proven]
- **What doesn't and why:** [what's deliberately out of scope at this tier — call out specific items from the 12h brief that this tier doesn't ship, e.g. SBOM, image signing, second alarm, second incident playbook, real ACM cert]
- **Known gaps that should change for production:** [top 3, ordered by blast radius]
- **Where the surprises are:** [things a new engineer reading the repo cold would mis-assume — e.g. "the task-definition is bootstrap-only; CI updates it out-of-band, so `terraform apply` doesn't roll us back"]
- **Who to ask:** [for the take-home, this is you + `aungpyaephyo-hx`]
