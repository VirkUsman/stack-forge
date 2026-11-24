mock_provider "aws" {
  mock_resource "aws_db_instance" {
    defaults = {
      master_user_secret = [{
        secret_arn    = "arn:aws:secretsmanager:eu-west-1:111122223333:secret:rds!db-0001-AbCdEf"
        kms_key_id    = "alias/aws/secretsmanager"
        secret_status = "active"
      }]
    }
  }
}

variables {
  name                     = "stackforge-test"
  environment              = "dev"
  vpc_id                   = "vpc-0123456789abcdef0"
  subnet_ids               = ["subnet-aaaa1111", "subnet-bbbb2222"]
  client_security_group_id = "sg-0123456789abcdef0"
}

run "database_is_private_and_encrypted" {
  command = plan

  assert {
    condition     = aws_db_instance.this.publicly_accessible == false
    error_message = "RDS must not be publicly accessible"
  }

  assert {
    condition     = aws_db_instance.this.storage_encrypted == true
    error_message = "storage must be encrypted"
  }
}

run "password_is_managed_by_secrets_manager" {
  command = plan

  assert {
    condition     = aws_db_instance.this.manage_master_user_password == true
    error_message = "the master password must come from Secrets Manager"
  }

  assert {
    condition     = aws_db_instance.this.password == null
    error_message = "no plain text password may be set"
  }
}

run "only_the_app_security_group_can_connect" {
  command = plan

  assert {
    condition     = aws_vpc_security_group_ingress_rule.from_app.referenced_security_group_id == "sg-0123456789abcdef0"
    error_message = "ingress must reference the application security group"
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.from_app.cidr_ipv4 == null
    error_message = "no CIDR based ingress is allowed on the database"
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.from_app.from_port == 5432 && aws_vpc_security_group_ingress_rule.from_app.to_port == 5432
    error_message = "only port 5432 may be open"
  }
}

run "dev_may_be_single_az" {
  command = plan

  assert {
    condition     = aws_db_instance.this.multi_az == false
    error_message = "dev defaults to a single zone to save money"
  }
}

run "prod_with_multi_az_is_accepted" {
  command = plan

  variables {
    environment = "prod"
    multi_az    = true
  }

  assert {
    condition     = aws_db_instance.this.multi_az == true && aws_db_instance.this.deletion_protection == true
    error_message = "prod must be multi-AZ with deletion protection"
  }
}

run "prod_without_multi_az_is_refused" {
  command = plan

  variables {
    environment = "prod"
    multi_az    = false
  }

  expect_failures = [aws_db_instance.this]
}

run "prod_cannot_skip_the_final_snapshot" {
  command = plan

  variables {
    environment         = "prod"
    multi_az            = true
    skip_final_snapshot = true
  }

  expect_failures = [aws_db_instance.this]
}

run "backups_cannot_be_switched_off" {
  command = plan

  variables {
    backup_retention_days = 0
  }

  expect_failures = [var.backup_retention_days]
}
