# ADR 0001: One gateway holds the provider keys; every other app asks the gateway

**Status:** Accepted · **Chapter:** 16

## Decision
Only the `llm-api` gateway has an LLM provider key. Chapter 17's library and Chapter 18's front
door call `http://llm-api/v1/chat` inside the cluster. The gateway has no Ingress; in Stage 4 a
NetworkPolicy lets only pods in `zero2ai` (and Prometheus) connect.

## Why
- **One secret in one place.** Rotating a key, or switching provider, is one change in one app.
- **One set of limits.** Maximum input size, maximum answer length, timeouts and retries are
  enforced once, for every caller.
- **One meter.** Tokens and estimated cost are counted in one place, so the spend alarm sees
  everything.
- **Swap providers without touching callers.** `LLM_PROVIDER=anthropic|openai|gemini|fake` is the
  only switch.

## Consequences
- The gateway is on the critical path of every AI feature: it runs 2+ copies across zones in
  Stage 4, and its own alerts page someone.
- Callers can't use provider-specific features (tools, images) until the gateway exposes them.
- Managed alternatives exist (Amazon Bedrock, Azure AI Foundry, Vertex AI): the same idea, run by
  the cloud. See the Stage 3 swap table.
