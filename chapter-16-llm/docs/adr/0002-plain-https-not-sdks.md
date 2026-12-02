# ADR 0002: Call providers over plain HTTPS (httpx), not three SDKs

**Status:** Accepted · **Chapter:** 16

## Decision
Each provider adapter (`app/gateway/providers.py`) builds the provider's documented REST request
with `httpx` and reads text and token counts from the JSON answer.

## Why
- **One dependency** instead of three SDKs and their own dependency trees: a smaller image and
  fewer CVEs for `pip-audit` and `grype` to find.
- **The request is visible.** A learner sees exactly what goes over the wire: URL, headers, body.
- **Testable offline.** `httpx.MockTransport` plays the provider in tests, so every adapter is
  checked on every commit without a key or a bill.
- **Our rules for retries and timeouts**, not each SDK's defaults.

## Consequences
- When a provider changes its API, we update ~20 lines ourselves (the tests show the expected
  shape). SDKs would hide that, until a major version forces a migration anyway.
- Model names change often; `LLM_MODEL` overrides the default without a new image.
