mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"sts:AssumeRole\",\"Principal\":{\"Service\":\"ecs-tasks.amazonaws.com\"}}]}"
    }
  }

  # The provider rejects the random strings a mock puts in ARN fields, so the
  # resources whose ARN feeds another resource get a well formed one.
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
  name               = "stackforge-test"
  environment        = "dev"
  vpc_id             = "vpc-0123456789abcdef0"
  public_subnet_ids  = ["subnet-aaaa1111", "subnet-bbbb2222"]
  private_subnet_ids = ["subnet-cccc3333", "subnet-dddd4444"]
  image              = "111122223333.dkr.ecr.eu-west-1.amazonaws.com/stackforge:1.0.0"
  ecr_repository_arn = "arn:aws:ecr:eu-west-1:111122223333:repository/stackforge"
  db_host            = "db.internal"
  db_name            = "app"
  db_secret_arn      = "arn:aws:secretsmanager:eu-west-1:111122223333:secret:rds!db-0001-AbCdEf"
  bucket_arn         = "arn:aws:s3:::stackforge-test-assets"
  bucket_name        = "stackforge-test-assets"
  region             = "eu-west-1"
}

# apply, not plan: both policies embed the log group ARN, which is unknown
# until the mocked resource exists.

run "no_iam_action_is_a_wildcard" {
  command = apply

  assert {
    condition = alltrue(flatten([
      for p in [aws_iam_role_policy.execution.policy, aws_iam_role_policy.task.policy] : [
        for s in jsondecode(p).Statement : [for a in s.Action : !strcontains(a, "*")]
      ]
    ]))
    error_message = "an IAM statement uses a wildcard action"
  }
}

run "only_the_ecr_token_call_uses_a_star_resource" {
  command = apply

  assert {
    condition = alltrue(flatten([
      for p in [aws_iam_role_policy.execution.policy, aws_iam_role_policy.task.policy] : [
        for s in jsondecode(p).Statement :
        s.Resource != "*" || s.Action == ["ecr:GetAuthorizationToken"]
      ]
    ]))
    error_message = "a statement with Resource * does something other than fetch the ECR token"
  }
}

run "task_role_reaches_only_its_own_bucket" {
  command = apply

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.task.policy).Statement :
      startswith(flatten([s.Resource])[0], "arn:aws:s3:::stackforge-test-assets")
    ])
    error_message = "the task role names a resource outside its bucket"
  }

  assert {
    condition = !contains(flatten([
      for s in jsondecode(aws_iam_role_policy.task.policy).Statement : s.Action
    ]), "s3:DeleteObject")
    error_message = "the task role must not delete objects"
  }
}

run "execution_role_reads_one_secret_only" {
  command = apply

  assert {
    condition = [
      for s in jsondecode(aws_iam_role_policy.execution.policy).Statement : s.Resource
      if contains(flatten([s.Action]), "secretsmanager:GetSecretValue")
    ] == [var.db_secret_arn]
    error_message = "the execution role may read exactly the database secret"
  }
}

run "tasks_are_private_and_only_the_alb_reaches_them" {
  command = plan

  assert {
    condition     = one(aws_ecs_service.this.network_configuration).assign_public_ip == false
    error_message = "tasks must not get public IPs"
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.tasks_from_alb.cidr_ipv4 == null
    error_message = "tasks accept traffic only from the ALB security group"
  }
}

run "database_password_never_sits_in_plain_environment" {
  command = apply

  assert {
    condition = !anytrue([
      for e in jsondecode(aws_ecs_task_definition.this.container_definitions)[0].environment :
      strcontains(upper(e.name), "PASSWORD")
    ])
    error_message = "a password is passed as a plain environment variable"
  }

  assert {
    condition = anytrue([
      for s in jsondecode(aws_ecs_task_definition.this.container_definitions)[0].secrets :
      s.name == "DB_PASSWORD"
    ])
    error_message = "DB_PASSWORD must come from the secrets block"
  }
}

run "dev_serves_plain_http_without_a_certificate" {
  command = plan

  assert {
    condition     = length(aws_lb_listener.https) == 0 && one(aws_lb_listener.http.default_action).type == "forward"
    error_message = "dev without a certificate forwards on port 80"
  }
}

run "prod_with_certificate_redirects_http_and_serves_https" {
  command = plan

  variables {
    environment     = "prod"
    desired_count   = 2
    certificate_arn = "arn:aws:acm:eu-west-1:111122223333:certificate/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition     = length(aws_lb_listener.https) == 1 && one(aws_lb_listener.http.default_action).type == "redirect"
    error_message = "prod redirects 80 to 443"
  }

  assert {
    condition     = aws_ecs_service.this.desired_count == 2
    error_message = "prod runs two tasks"
  }
}

run "prod_without_a_certificate_is_refused" {
  command = plan

  variables {
    environment   = "prod"
    desired_count = 2
  }

  expect_failures = [aws_lb.this]
}

run "prod_with_one_task_is_refused" {
  command = plan

  variables {
    environment     = "prod"
    desired_count   = 1
    certificate_arn = "arn:aws:acm:eu-west-1:111122223333:certificate/00000000-0000-0000-0000-000000000000"
  }

  expect_failures = [aws_ecs_service.this]
}

run "failed_deployments_roll_back" {
  command = plan

  assert {
    condition     = one(aws_ecs_service.this.deployment_circuit_breaker).rollback == true
    error_message = "the circuit breaker must roll back"
  }
}
