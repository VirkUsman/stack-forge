mock_provider "aws" {}

variables {
  bucket_name = "stackforge-test-assets"
}

run "public_access_is_fully_blocked" {
  command = plan

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.this.block_public_acls,
      aws_s3_bucket_public_access_block.this.block_public_policy,
      aws_s3_bucket_public_access_block.this.ignore_public_acls,
      aws_s3_bucket_public_access_block.this.restrict_public_buckets,
    ])
    error_message = "all four public access switches must be on"
  }
}

run "objects_are_versioned_and_encrypted" {
  command = plan

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "versioning must be enabled"
  }

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.this.rule).apply_server_side_encryption_by_default).sse_algorithm == "AES256"
    error_message = "default encryption must be on"
  }
}

# apply, not plan: the policy embeds the bucket ARN, which is unknown until the
# (mocked) bucket exists, and an unknown value cannot be decoded.
run "plain_http_is_denied_by_policy" {
  command = apply

  assert {
    condition     = jsondecode(aws_s3_bucket_policy.tls_only.policy).Statement[0].Condition.Bool["aws:SecureTransport"] == "false"
    error_message = "the policy must deny requests that do not use TLS"
  }

  assert {
    condition     = jsondecode(aws_s3_bucket_policy.tls_only.policy).Statement[0].Effect == "Deny"
    error_message = "the TLS statement must be a Deny"
  }
}

run "buckets_are_not_force_destroyable_by_default" {
  command = plan

  assert {
    condition     = aws_s3_bucket.this.force_destroy == false
    error_message = "force_destroy must default to false"
  }
}

run "rejects_an_uppercase_bucket_name" {
  command = plan

  variables {
    bucket_name = "Stackforge_Assets"
  }

  expect_failures = [var.bucket_name]
}
