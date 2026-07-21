#!/usr/bin/env bash
# Bootstrap Terraform Remote State Backend
# Run this ONCE before initializing Terraform with S3 backend
#
# This script creates:
# - S3 bucket with versioning and encryption for state storage
# - DynamoDB table for state locking
#
# Azure equivalent: az storage account create + az storage container create

set -euo pipefail

# Configuration
BUCKET_NAME="${TF_STATE_BUCKET:-erp-multi-tier-terraform-state}"
DYNAMODB_TABLE="${TF_LOCK_TABLE:-erp-multi-tier-terraform-locks}"
REGION="${AWS_REGION:-us-east-1}"
PROJECT_NAME="erp-multi-tier"

echo "=========================================="
echo "Terraform Backend Bootstrap"
echo "=========================================="
echo "Bucket:    ${BUCKET_NAME}"
echo "Table:     ${DYNAMODB_TABLE}"
echo "Region:    ${REGION}"
echo "=========================================="

# Check AWS CLI is configured
if ! aws sts get-caller-identity &>/dev/null; then
    echo "ERROR: AWS CLI not configured. Run 'aws configure' first."
    exit 1
fi

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "AWS Account: ${ACCOUNT_ID}"

# Create S3 bucket for state storage
echo ""
echo "Creating S3 bucket for Terraform state..."

if aws s3api head-bucket --bucket "${BUCKET_NAME}" 2>/dev/null; then
    echo "Bucket ${BUCKET_NAME} already exists, skipping creation."
else
    # Create bucket (LocationConstraint not needed for us-east-1)
    if [[ "${REGION}" == "us-east-1" ]]; then
        aws s3api create-bucket \
            --bucket "${BUCKET_NAME}" \
            --region "${REGION}"
    else
        aws s3api create-bucket \
            --bucket "${BUCKET_NAME}" \
            --region "${REGION}" \
            --create-bucket-configuration LocationConstraint="${REGION}"
    fi
    echo "Created bucket: ${BUCKET_NAME}"
fi

# Enable versioning
echo "Enabling versioning on S3 bucket..."
aws s3api put-bucket-versioning \
    --bucket "${BUCKET_NAME}" \
    --versioning-configuration Status=Enabled

# Enable server-side encryption
echo "Enabling server-side encryption..."
aws s3api put-bucket-encryption \
    --bucket "${BUCKET_NAME}" \
    --server-side-encryption-configuration '{
        "Rules": [{
            "ApplyServerSideEncryptionByDefault": {
                "SSEAlgorithm": "AES256"
            },
            "BucketKeyEnabled": true
        }]
    }'

# Block public access
echo "Blocking public access..."
aws s3api put-public-access-block \
    --bucket "${BUCKET_NAME}" \
    --public-access-block-configuration '{
        "BlockPublicAcls": true,
        "IgnorePublicAcls": true,
        "BlockPublicPolicy": true,
        "RestrictPublicBuckets": true
    }'

# Add bucket policy to enforce encryption
echo "Adding bucket policy..."
aws s3api put-bucket-policy \
    --bucket "${BUCKET_NAME}" \
    --policy "{
        \"Version\": \"2012-10-17\",
        \"Statement\": [
            {
                \"Sid\": \"EnforceTLS\",
                \"Effect\": \"Deny\",
                \"Principal\": \"*\",
                \"Action\": \"s3:*\",
                \"Resource\": [
                    \"arn:aws:s3:::${BUCKET_NAME}\",
                    \"arn:aws:s3:::${BUCKET_NAME}/*\"
                ],
                \"Condition\": {
                    \"Bool\": {
                        \"aws:SecureTransport\": \"false\"
                    }
                }
            }
        ]
    }"

# Add lifecycle rule to clean up old versions
echo "Adding lifecycle rule for old state versions..."
aws s3api put-bucket-lifecycle-configuration \
    --bucket "${BUCKET_NAME}" \
    --lifecycle-configuration '{
        "Rules": [{
            "ID": "CleanupOldStateVersions",
            "Status": "Enabled",
            "Filter": {},
            "NoncurrentVersionExpiration": {
                "NoncurrentDays": 90
            },
            "AbortIncompleteMultipartUpload": {
                "DaysAfterInitiation": 7
            }
        }]
    }'

# Tag the bucket
echo "Tagging S3 bucket..."
aws s3api put-bucket-tagging \
    --bucket "${BUCKET_NAME}" \
    --tagging "TagSet=[
        {Key=Project,Value=${PROJECT_NAME}},
        {Key=Purpose,Value=terraform-state},
        {Key=ManagedBy,Value=bootstrap-script}
    ]"

# Create DynamoDB table for state locking
echo ""
echo "Creating DynamoDB table for state locking..."

if aws dynamodb describe-table --table-name "${DYNAMODB_TABLE}" --region "${REGION}" &>/dev/null; then
    echo "Table ${DYNAMODB_TABLE} already exists, skipping creation."
else
    aws dynamodb create-table \
        --table-name "${DYNAMODB_TABLE}" \
        --attribute-definitions AttributeName=LockID,AttributeType=S \
        --key-schema AttributeName=LockID,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST \
        --region "${REGION}" \
        --tags \
            Key=Project,Value="${PROJECT_NAME}" \
            Key=Purpose,Value=terraform-locks \
            Key=ManagedBy,Value=bootstrap-script

    echo "Waiting for table to become active..."
    aws dynamodb wait table-exists --table-name "${DYNAMODB_TABLE}" --region "${REGION}"
    echo "Created table: ${DYNAMODB_TABLE}"
fi

# Enable point-in-time recovery for DynamoDB
echo "Enabling point-in-time recovery for DynamoDB..."
aws dynamodb update-continuous-backups \
    --table-name "${DYNAMODB_TABLE}" \
    --region "${REGION}" \
    --point-in-time-recovery-specification PointInTimeRecoveryEnabled=true || true

echo ""
echo "=========================================="
echo "Bootstrap Complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Update infrastructure/backend.tf with your bucket name if different"
echo "2. Run: cd infrastructure && terraform init"
echo "3. Run: terraform plan"
echo ""
echo "State file locations by environment:"
echo "  dev:     s3://${BUCKET_NAME}/dev/terraform.tfstate"
echo "  staging: s3://${BUCKET_NAME}/staging/terraform.tfstate"
echo "  prod:    s3://${BUCKET_NAME}/prod/terraform.tfstate"
echo ""
