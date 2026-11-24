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
  certificate_arn    = "arn:aws:acm:eu-west-1:111122223333:certificate/00000000-0000-0000-0000-000000000000"
}

run "prod_database_is_multi_az_protected_and_backed_up" {
  command = plan

  assert {
    condition     = module.database.aws_db_instance.this.multi_az == true
    error_message = "prod must have multi-AZ"
  }

  assert {
    condition     = module.database.aws_db_instance.this.deletion_protection == true && module.database.aws_db_instance.this.skip_final_snapshot == false
    error_message = "prod keeps deletion protection and a final snapshot"
  }

  assert {
    condition     = module.database.aws_db_instance.this.backup_retention_period >= 7
    error_message = "prod keeps at least a week of backups"
  }
}

run "prod_database_is_not_publicly_accessible" {
  command = plan

  assert {
    condition     = module.database.aws_db_instance.this.publicly_accessible == false
    error_message = "RDS must not be publicly accessible"
  }
}

run "prod_survives_losing_a_zone" {
  command = plan

  assert {
    condition     = length(module.network.aws_nat_gateway.this) == 3
    error_message = "prod has one NAT gateway per zone"
  }

  assert {
    condition     = module.service.aws_ecs_service.this.desired_count >= 2
    error_message = "prod runs at least two tasks"
  }
}

run "prod_terminates_tls_and_keeps_the_bucket" {
  command = plan

  assert {
    condition     = length(module.service.aws_lb_listener.https) == 1
    error_message = "prod serves HTTPS"
  }

  assert {
    condition     = module.storage.aws_s3_bucket.this.force_destroy == false
    error_message = "prod bucket must not be force destroyable"
  }
}

run "prod_refuses_a_latest_image" {
  command = plan

  variables {
    image = "111122223333.dkr.ecr.eu-west-1.amazonaws.com/stackforge:latest"
  }

  expect_failures = [var.image]
}
