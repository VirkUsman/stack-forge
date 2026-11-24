mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Principal\":{\"Service\":\"ecs-tasks.amazonaws.com\"}}]}"
    }
  }

  mock_resource "aws_db_instance" {
    defaults = {
      master_user_secret = [{
        secret_arn    = "arn:aws:secretsmanager:eu-west-1:111122223333:secret:rds!db-0001-AbCdEf"
        kms_key_id    = "alias/aws/secretsmanager"
        secret_status = "active"
      }]
    }
  }

  mock_resource "aws_s3_bucket" {
    defaults = { arn = "arn:aws:s3:::mock-bucket" }
  }

  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111122223333:role/mock" }
  }

  mock_resource "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-west-1:111122223333:loadbalancer/app/mock/0123456789abcdef" }
  }

  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:eu-west-1:111122223333:targetgroup/mock/0123456789abcdef" }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:eu-west-1:111122223333:log-group:/ecs/mock" }
  }

  mock_resource "aws_ecs_task_definition" {
    defaults = { arn = "arn:aws:ecs:eu-west-1:111122223333:task-definition/mock:1" }
  }
}

variables {
  image              = "111122223333.dkr.ecr.eu-west-1.amazonaws.com/stackforge:1.4.2"
  ecr_repository_arn = "arn:aws:ecr:eu-west-1:111122223333:repository/stackforge"
  bucket_suffix      = "111122223333"
}

run "dev_is_small_and_disposable" {
  command = apply

  assert {
    condition     = module.database.address != "" && output.url != ""
    error_message = "dev should plan and apply end to end against mocks"
  }

  assert {
    condition     = length(module.network.private_subnet_ids) == 2
    error_message = "dev uses two zones"
  }
}

run "dev_database_is_still_private_and_encrypted" {
  command = plan

  assert {
    condition     = module.database.aws_db_instance.this.publicly_accessible == false && module.database.aws_db_instance.this.storage_encrypted == true
    error_message = "dev is not allowed to cut corners on exposure or encryption"
  }
}

run "dev_has_no_multi_az_and_one_task" {
  command = plan

  assert {
    condition     = module.database.aws_db_instance.this.multi_az == false && module.service.aws_ecs_service.this.desired_count == 1
    error_message = "dev should be the cheap shape"
  }
}

run "dev_bucket_is_still_not_public" {
  command = plan

  assert {
    condition     = module.storage.aws_s3_bucket_public_access_block.this.block_public_acls && module.storage.aws_s3_bucket_public_access_block.this.restrict_public_buckets
    error_message = "the dev bucket must block public access"
  }
}
