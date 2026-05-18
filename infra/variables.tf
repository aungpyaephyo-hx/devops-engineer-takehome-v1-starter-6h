variable "region" {
  description = "AWS region. Singapore preferred for this take-home; us-east-1 accepted if defended."
  type        = string
  default     = "ap-southeast-1"
}

variable "name_prefix" {
  description = "Prefix for all resource names. Keep short — some AWS resources have name length limits."
  type        = string
  default     = "dout" # devops-take-home

  validation {
    condition     = length(var.name_prefix) <= 8 && can(regex("^[a-z][a-z0-9-]*$", var.name_prefix))
    error_message = "name_prefix must be ≤8 chars, start with a lowercase letter, and contain only lowercase letters, digits, and hyphens."
  }
}

variable "github_org" {
  description = "GitHub org/user owning your private fork. Used in the OIDC trust policy sub claim. Set in terraform.tfvars."
  type        = string
  default     = "your-github-org"
}

variable "github_repo" {
  description = "GitHub repo name of your private fork. Used in the OIDC trust policy sub claim. Set in terraform.tfvars."
  type        = string
  default     = "devops-eng-id-v1-starter-6h"
}

variable "github_deploy_ref" {
  description = "Git ref the OIDC trust policy allows deployments from. Default: the main branch. Override only if you justify it."
  type        = string
  default     = "ref:refs/heads/main"
}

variable "rds_instance_class" {
  description = "RDS instance class. t4g.micro is fine for this take-home."
  type        = string
  default     = "db.t4g.micro"
}

variable "log_retention_days" {
  description = "CloudWatch log group retention. 30 days is a defensible default for a take-home; production likely wants longer."
  type        = number
  default     = 30
}
