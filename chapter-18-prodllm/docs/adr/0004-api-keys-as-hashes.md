# ADR 0004: Callers use API keys; only their SHA-256 hashes are stored

**Status:** Accepted · **Chapter:** 18

## Decision
`make keys` creates random keys (`zk_` + 32 random URL-safe characters), writes them once to a
file only you can read, and stores only `sha256(key)` with the caller's name, daily token budget
and optional rate in Secrets Manager. The front door hashes each presented key and looks it up.

## Why
- A leaked config, secret or backup can't be used to call the API: hashes don't work as keys.
- Long random keys make guessing hopeless, so a fast hash is enough (passwords chosen by people
  need slow hashes; random keys don't).
- Simple to rotate: make a new key, update the secret, give the new key to its owner.

## Consequences
- Lost keys can't be recovered, only replaced.
- For people (not programs), put single sign-on in front instead (Amazon Cognito or your
  company's identity provider on the ALB). See the readiness review.
