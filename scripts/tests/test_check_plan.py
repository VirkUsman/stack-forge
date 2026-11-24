import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))
import check_plan  # noqa: E402


def rc(address, rtype, actions, after=None):
    return {
        "address": address,
        "type": rtype,
        "change": {"actions": actions, "after": after or {}},
    }


def plan(*changes, drift=()):
    return {
        "resource_changes": list(changes),
        "resource_drift": [{"address": a} for a in drift],
    }


class CheckPlan(unittest.TestCase):
    def test_empty_plan_is_clean(self):
        self.assertEqual(check_plan.run(plan(), "dev", True)[0], 0)

    def test_noop_and_read_are_not_changes(self):
        p = plan(rc("a", "aws_vpc", ["no-op"]), rc("b", "aws_vpc", ["read"]))
        self.assertEqual(check_plan.changes_of(p), [])

    def test_create_is_fine_by_default(self):
        p = plan(rc("aws_s3_bucket.x", "aws_s3_bucket", ["create"]))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 0)

    def test_create_fails_when_no_changes_expected(self):
        p = plan(rc("aws_s3_bucket.x", "aws_s3_bucket", ["create"]))
        code, lines = check_plan.run(p, "dev", True)
        self.assertEqual(code, 1)
        self.assertIn("PENDING", lines[0])

    def test_drift_is_exit_1(self):
        code, lines = check_plan.run(plan(drift=["aws_db_instance.this"]), "dev", False)
        self.assertEqual(code, 1)
        self.assertIn("aws_db_instance.this", lines[0])

    def test_replacing_a_database_is_forbidden(self):
        p = plan(rc("aws_db_instance.this", "aws_db_instance", ["delete", "create"]))
        code, lines = check_plan.run(p, "dev", False)
        self.assertEqual(code, 2)
        self.assertIn("replace", lines[0])

    def test_deleting_a_bucket_is_forbidden(self):
        p = plan(rc("aws_s3_bucket.this", "aws_s3_bucket", ["delete"]))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 2)

    def test_deleting_a_log_group_is_allowed_in_dev_but_not_prod(self):
        p = plan(rc("aws_cloudwatch_log_group.this", "aws_cloudwatch_log_group", ["delete"]))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 0)
        self.assertEqual(check_plan.run(p, "prod", False)[0], 2)

    def test_public_database_is_forbidden(self):
        p = plan(rc("aws_db_instance.this", "aws_db_instance", ["update"], {"publicly_accessible": True}))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 2)

    def test_prod_database_losing_multi_az_is_forbidden_but_dev_may(self):
        p = plan(rc("aws_db_instance.this", "aws_db_instance", ["update"], {"multi_az": False}))
        self.assertEqual(check_plan.run(p, "prod", False)[0], 2)
        self.assertEqual(check_plan.run(p, "dev", False)[0], 0)

    def test_public_access_switch_off_is_forbidden(self):
        p = plan(
            rc(
                "aws_s3_bucket_public_access_block.this",
                "aws_s3_bucket_public_access_block",
                ["update"],
                {"block_public_acls": True, "restrict_public_buckets": False},
            )
        )
        code, lines = check_plan.run(p, "dev", False)
        self.assertEqual(code, 2)
        self.assertIn("restrict_public_buckets", lines[0])

    def test_wildcard_iam_action_is_forbidden(self):
        pol = json.dumps({"Statement": [{"Effect": "Allow", "Action": ["s3:*"], "Resource": "*"}]})
        p = plan(rc("aws_iam_role_policy.task", "aws_iam_role_policy", ["update"], {"policy": pol}))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 2)

    def test_scoped_iam_policy_passes(self):
        pol = json.dumps({"Statement": [{"Effect": "Allow", "Action": "s3:GetObject", "Resource": "arn:aws:s3:::b/*"}]})
        p = plan(rc("aws_iam_role_policy.task", "aws_iam_role_policy", ["update"], {"policy": pol}))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 0)

    def test_deny_statement_with_wildcard_is_not_a_grant(self):
        pol = json.dumps({"Statement": [{"Effect": "Deny", "Action": "s3:*", "Resource": "*"}]})
        p = plan(rc("aws_iam_role_policy.task", "aws_iam_role_policy", ["update"], {"policy": pol}))
        self.assertEqual(check_plan.run(p, "dev", False)[0], 0)

    def test_forbidden_wins_over_drift(self):
        p = plan(rc("aws_vpc.this", "aws_vpc", ["delete"]), drift=["aws_lb.this"])
        self.assertEqual(check_plan.run(p, "dev", False)[0], 2)

    def test_main_reads_a_file_and_returns_the_code(self):
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as fh:
            json.dump(plan(drift=["aws_lb.this"]), fh)
        try:
            self.assertEqual(check_plan.main([fh.name]), 1)
        finally:
            os.unlink(fh.name)


if __name__ == "__main__":
    unittest.main()
