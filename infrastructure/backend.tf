# Terraform Remote State Backend
# S3 + DynamoDB for state locking and consistency
# Azure equivalent: Azure Storage Account + Blob container with lease locking

# IMPORTANT: Bootstrap these resources BEFORE running terraform init with this backend
# See: ../scripts/bootstrap-backend.sh

terraform {
  backend "s3" {
    bucket         = "erp-multi-tier-terraform-state"
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "erp-multi-tier-terraform-locks"

    # Enable versioning for state file history
    # Configured in bootstrap script
  }
}

# Note: The S3 bucket and DynamoDB table must be created before using this backend.
# Run the bootstrap script first:
#   ./scripts/bootstrap-backend.sh
#
# The backend configuration uses:
# - S3 bucket with versioning enabled for state history
# - Server-side encryption with AWS-managed keys (SSE-S3)
# - DynamoDB table for state locking to prevent concurrent modifications
# - Separate state files per environment (dev/staging/prod)
