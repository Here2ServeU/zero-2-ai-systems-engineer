# ADR 0003: Pin every action to a commit SHA

**Status:** Accepted · **Chapter:** 09

## Context
`uses: some/action@v4` runs whatever commit the `v4` tag points to *today*. Tags can be moved; real
supply-chain attacks have pushed malicious code to existing tags of popular actions.

## Decision
Every `uses:` is a 40-character commit SHA with the version in a comment. Tools we download in a
`run:` step (gitleaks, actionlint) are pinned by version **and** checked against a SHA-256.
Dependabot (`github-actions` ecosystem) proposes upgrades as pull requests, which CI tests.

## Consequences
- Upgrades are deliberate and reviewable.
- Slightly noisier diffs.
