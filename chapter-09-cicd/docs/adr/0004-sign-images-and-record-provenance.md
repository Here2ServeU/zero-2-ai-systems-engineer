# ADR 0004: Sign every image and record how it was built

**Status:** Accepted · **Chapter:** 09 (Stage 4)

## Context
A registry tells you an image exists, not who built it or from what. If someone pushes an image
with stolen credentials, servers would run it.

## Decision
The release workflow:
1. pushes to an ECR repository with **immutable tags** (`sha-<commit>` can never be overwritten);
2. **signs** the image digest with cosign *keyless* signing (the signature is tied to the
   workflow's GitHub identity; no private key to lose);
3. attaches the **SBOM** as a signed attestation;
4. records **build provenance** with `actions/attest-build-provenance` (which repo, commit,
   workflow, and runner built it).

`stage-4-harden/verify-image.sh` checks all three before you deploy.

## Consequences
- Verification is a manual step in this chapter. Chapter 10 makes the cluster refuse unsigned images.
- Signatures are recorded in the public Sigstore transparency log (fine for this public course;
  private companies may run their own).
