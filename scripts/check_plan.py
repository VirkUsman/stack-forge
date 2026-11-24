#!/usr/bin/env python3
"""Check a Terraform plan for drift and for changes this repo forbids.

    terraform plan -out=plan.tfplan
    terraform show -json plan.tfplan > plan.json
    python3 scripts/check_plan.py plan.json --env prod

Exit codes:
    0  nothing to report
    1  drift, or (with --expect-no-changes) any pending change
    2  a forbidden change is in the plan

Forbidden means one of: deleting or replacing a protected resource type, any
delete at all when --env prod, a public or unencrypted database, a public
access block with a switch off, an IAM policy that grants a wildcard action.
Standard library only, so CI needs no pip install.
"""

import argparse
import json
import sys

# Replacing one of these loses data or identity.
PROTECTED_TYPES = {
    "aws_db_instance",
    "aws_s3_bucket",
    "aws_vpc",
    "aws_secretsmanager_secret",
    "aws_kms_key",
}

IAM_POLICY_TYPES = {"aws_iam_role_policy", "aws_iam_policy"}

PUBLIC_ACCESS_SWITCHES = (
    "block_public_acls",
    "block_public_policy",
    "ignore_public_acls",
    "restrict_public_buckets",
)


def changes_of(plan):
    """Resource changes that do something. A no-op or a read is not a change."""
    out = []
    for rc in plan.get("resource_changes", []):
        actions = rc.get("change", {}).get("actions", [])
        if actions in (["no-op"], ["read"]):
            continue
        out.append(rc)
    return out


def drift_of(plan):
    """Addresses that changed outside Terraform since the last apply."""
    return [d["address"] for d in plan.get("resource_drift", [])]


def _wildcard_actions(policy_json):
    try:
        doc = json.loads(policy_json)
    except (TypeError, ValueError):
        return []
    found = []
    for stmt in doc.get("Statement", []):
        if stmt.get("Effect") != "Allow":
            continue
        actions = stmt.get("Action", [])
        if isinstance(actions, str):
            actions = [actions]
        found.extend(a for a in actions if "*" in a)
    return found


def forbidden_changes(plan, env):
    """Return a list of human readable reasons. Empty means the plan is allowed."""
    reasons = []
    for rc in changes_of(plan):
        addr = rc["address"]
        rtype = rc["type"]
        change = rc["change"]
        actions = change.get("actions", [])
        after = change.get("after") or {}
        destroys = "delete" in actions

        if destroys and rtype in PROTECTED_TYPES:
            verb = "replace" if "create" in actions else "delete"
            reasons.append(f"{addr}: would {verb} a protected {rtype}")
        elif destroys and env == "prod":
            reasons.append(f"{addr}: prod plans may not delete anything")

        if destroys and "create" not in actions:
            continue  # nothing after the change to inspect

        if rtype == "aws_db_instance":
            if after.get("publicly_accessible") is True:
                reasons.append(f"{addr}: publicly_accessible is true")
            if after.get("storage_encrypted") is False:
                reasons.append(f"{addr}: storage_encrypted is false")
            if env == "prod" and after.get("multi_az") is False:
                reasons.append(f"{addr}: prod database is not multi-AZ")
            if env == "prod" and after.get("deletion_protection") is False:
                reasons.append(f"{addr}: prod database lost deletion protection")

        if rtype == "aws_s3_bucket_public_access_block":
            off = [k for k in PUBLIC_ACCESS_SWITCHES if after.get(k) is False]
            if off:
                reasons.append(f"{addr}: public access switch off: {', '.join(off)}")

        if rtype in IAM_POLICY_TYPES:
            wild = _wildcard_actions(after.get("policy"))
            if wild:
                reasons.append(f"{addr}: wildcard IAM action {', '.join(sorted(set(wild)))}")
    return reasons


def run(plan, env, expect_no_changes):
    """Return (exit_code, lines)."""
    lines = []
    reasons = forbidden_changes(plan, env)
    for r in reasons:
        lines.append(f"FORBIDDEN  {r}")
    if reasons:
        return 2, lines

    drift = drift_of(plan)
    for addr in drift:
        lines.append(f"DRIFT      {addr} changed outside Terraform")

    pending = changes_of(plan)
    if expect_no_changes:
        for rc in pending:
            lines.append(f"PENDING    {rc['address']}: {'+'.join(rc['change']['actions'])}")

    if drift or (expect_no_changes and pending):
        return 1, lines

    lines.append(f"ok  {len(pending)} change(s), no drift, nothing forbidden")
    return 0, lines


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("plan_json", help="output of: terraform show -json <planfile>")
    ap.add_argument("--env", choices=["dev", "prod"], default="dev")
    ap.add_argument(
        "--expect-no-changes",
        action="store_true",
        help="exit 1 if the plan holds any change, for a scheduled drift job",
    )
    args = ap.parse_args(argv)

    with open(args.plan_json, encoding="utf-8") as fh:
        plan = json.load(fh)

    code, lines = run(plan, args.env, args.expect_no_changes)
    print("\n".join(lines))
    return code


if __name__ == "__main__":
    sys.exit(main())
