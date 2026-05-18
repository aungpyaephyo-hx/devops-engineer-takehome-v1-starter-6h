# S3 + DynamoDB remote state backend.
#
# Stretch tier: uncomment, create the bucket + table out-of-band (chicken-and-egg),
# then `terraform init -migrate-state`.
#
# Required tier: leave commented; local state is fine for the take-home.

# terraform {
#   backend "s3" {
#     bucket         = "dout-tfstate-<your-account-id>"
#     key            = "infra/terraform.tfstate"
#     region         = "ap-southeast-1"
#     dynamodb_table = "dout-tfstate-lock"
#     encrypt        = true
#   }
# }
