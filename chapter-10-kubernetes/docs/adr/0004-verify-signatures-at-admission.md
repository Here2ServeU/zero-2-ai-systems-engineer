# ADR 0004: The cluster refuses images that weren't signed by our release workflow

**Status:** Accepted · **Chapter:** 10 (Stage 4), closing the loop from Chapter 09 ADR 0004

## Context
Chapter 09 signs every released image with cosign (keyless, tied to the `ch09-release-aws.yml`
workflow on `main`). A signature nobody checks protects nothing.

## Options
- **A. Verify by hand** before deploying (`make verify` in Chapter 09). Easy to skip.
- **B. Kyverno `verifyImages` policy.** An admission webhook checks the signature of every pod's
  image before Kubernetes accepts it, and pins the pod to the verified digest.
- **C. Sigstore policy-controller.** Similar; fewer other uses.
- **Cloud-specific:** GKE Binary Authorization; Azure Policy with Ratify.

## Decision
B on EKS: `stage-4-harden/policies/require-signed-images.yaml`, enforced in the `zero2ai`
namespace for the `fraud-api` repositories. Kyverno reads signatures from ECR through EKS Pod
Identity (read-only ECR, `module "kyverno_role"`).

## Consequences
- After `make harden-policy`, only `SIGNED_IMAGE` (from Chapter 09's release) runs; a hand-built
  `make build` image is refused, and `make test4` proves it.
- Kyverno runs 1 replica in the course; a production cluster runs 3, because a down webhook can
  block deployments.
- Signature checks need outbound access to the Sigstore transparency log (rekor.sigstore.dev).
