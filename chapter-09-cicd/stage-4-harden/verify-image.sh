#!/usr/bin/env bash
# Stage 4: before you run an image, prove it was built by YOUR release
# workflow, from main, and hasn't been changed since.
#
#   bash stage-4-harden/verify-image.sh <image-uri-with-tag-or-digest> [owner/repo]
#
# Needs: cosign (brew install cosign), gh (GitHub CLI), and permission to pull
# the image (for ECR: aws ecr get-login-password | docker login ...).
set -euo pipefail

IMAGE="${1:?usage: verify-image.sh <image> [owner/repo]}"
REPO="${2:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"
IDENTITY="^https://github.com/${REPO}/.github/workflows/ch09-release-aws.yml@refs/heads/main$"
ISSUER="https://token.actions.githubusercontent.com"

echo ">>> 1/3 Signature: signed by the release workflow on main?"
cosign verify --certificate-identity-regexp "$IDENTITY" --certificate-oidc-issuer "$ISSUER" "$IMAGE" >/dev/null
echo "    PASS"

echo ">>> 2/3 SBOM attestation: list of contents signed by the same workflow?"
cosign verify-attestation --type spdxjson \
  --certificate-identity-regexp "$IDENTITY" --certificate-oidc-issuer "$ISSUER" "$IMAGE" >/dev/null
echo "    PASS"

echo ">>> 3/3 Provenance: built from this repository by GitHub Actions?"
gh attestation verify "oci://${IMAGE}" --repo "$REPO" >/dev/null
echo "    PASS"

echo "Verified: $IMAGE"
