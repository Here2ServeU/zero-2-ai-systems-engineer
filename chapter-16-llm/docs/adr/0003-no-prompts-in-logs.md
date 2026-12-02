# ADR 0003: Never log prompts or answers

**Status:** Accepted · **Chapter:** 16

## Decision
The gateway logs one JSON line per request with: request ID, outcome, HTTP status, time, token
counts, attempts. It never logs the system instruction, the messages, the answer, or a provider's
error body (which can echo the prompt). A test sends a card number and checks it's not in the logs.

## Why
Customers type account numbers, names and worse into chat boxes. Logs are copied to many places,
kept for months, and read by many people. A bank can't let them become a second copy of every
customer conversation.

## Consequences
- Debugging a bad answer needs the caller's request ID and the caller's own (controlled) record.
- Chapter 18 adds redaction before anything reaches the provider at all.
