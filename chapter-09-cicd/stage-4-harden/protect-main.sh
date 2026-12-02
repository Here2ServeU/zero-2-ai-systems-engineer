#!/usr/bin/env bash
# Stage 4: lock the front gate of YOUR repository.
#
#   - main only changes through pull requests
#   - the robot inspector's checks must be green before merging
#   - no force-pushes, no deleting main
#   - release and apply environments only run from main; apply needs a human OK
#
# Needs the GitHub CLI logged in as the repo owner: gh auth login
# Usage:
#   bash stage-4-harden/protect-main.sh                  # solo learner: 0 required reviews
#   REVIEWS=1 bash stage-4-harden/protect-main.sh        # team: 1 approving review required
#
# This CHANGES your repository settings. Read it before running it.
set -euo pipefail

REPO="${REPO:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"
REVIEWS="${REVIEWS:-0}"
ME_ID="$(gh api user -q .id)"

echo "Repository: $REPO   required approving reviews: $REVIEWS"
read -r -p "Apply branch protection and environments to $REPO? [y/N] " answer
[ "$answer" = "y" ] || { echo "Nothing changed."; exit 0; }

echo ">>> Protecting main"
gh api -X PUT "repos/${REPO}/branches/main/protection" --input - <<JSON
{
  "required_status_checks": {
    "strict": true,
    "contexts": [
      "Lint, test, audit (Python)",
      "Terraform fmt, validate, test, lint, scan (Ch 07-09)",
      "Secret scan (gitleaks)",
      "Lint workflow files (actionlint)",
      "Build, scan, SBOM, smoke-test the image"
    ]
  },
  "enforce_admins": false,
  "required_pull_request_reviews": {
    "required_approving_review_count": ${REVIEWS},
    "dismiss_stale_reviews": true
  },
  "restrictions": null,
  "required_linear_history": true,
  "allow_force_pushes": false,
  "allow_deletions": false,
  "required_conversation_resolution": true
}
JSON

echo ">>> Release environments: main branch only"
for env in aws-release azure-release gcp-release; do
  gh api -X PUT "repos/${REPO}/environments/${env}" --input - <<JSON >/dev/null
{ "deployment_branch_policy": { "protected_branches": true, "custom_branch_policies": false } }
JSON
  echo "    ${env}"
done

echo ">>> aws-dev environment: main only, and you approve every apply"
gh api -X PUT "repos/${REPO}/environments/aws-dev" --input - <<JSON >/dev/null
{
  "reviewers": [ { "type": "User", "id": ${ME_ID} } ],
  "deployment_branch_policy": { "protected_branches": true, "custom_branch_policies": false }
}
JSON

echo "Done. Check: Settings -> Branches, and Settings -> Environments."
