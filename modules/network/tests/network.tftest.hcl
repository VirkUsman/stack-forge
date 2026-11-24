mock_provider "aws" {}

variables {
  name = "t"
  azs  = ["eu-west-1a", "eu-west-1b"]
}

run "two_zones_get_two_public_and_two_private_subnets" {
  command = plan

  assert {
    condition     = length(aws_subnet.public) == 2 && length(aws_subnet.private) == 2
    error_message = "expected one public and one private subnet per zone"
  }

  assert {
    condition     = alltrue([for s in aws_subnet.public : s.map_public_ip_on_launch == false])
    error_message = "public subnets must not hand out public IPs by default"
  }
}

run "subnet_ranges_do_not_overlap" {
  command = plan

  assert {
    condition = length(distinct(concat(
      [for s in aws_subnet.public : s.cidr_block],
      [for s in aws_subnet.private : s.cidr_block],
    ))) == 4
    error_message = "subnet CIDRs collide"
  }

  assert {
    condition     = aws_subnet.private[0].cidr_block == "10.20.128.0/20"
    error_message = "first private subnet moved, a plan would replace it"
  }
}

run "one_shared_nat_by_default" {
  command = plan

  assert {
    condition     = length(aws_nat_gateway.this) == 1
    error_message = "single_nat_gateway defaults to true"
  }
}

run "one_nat_per_zone_when_asked" {
  command = plan

  variables {
    single_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 2
    error_message = "expected a NAT gateway in each zone"
  }
}

run "rejects_a_single_zone" {
  command = plan

  variables {
    azs = ["eu-west-1a"]
  }

  expect_failures = [var.azs]
}

run "rejects_a_non_slash_16_range" {
  command = plan

  variables {
    cidr_block = "10.0.0.0/24"
  }

  expect_failures = [var.cidr_block]
}
