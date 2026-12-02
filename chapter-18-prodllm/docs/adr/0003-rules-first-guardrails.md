# ADR 0003: Deterministic guardrails first

**Status:** Accepted · **Chapter:** 18

## Decision
The front door's guardrails are plain rules (`app/frontdoor/guardrails.py`):
- **Redact, don't block,** personal data: card numbers (with the Luhn check-digit test to avoid
  false alarms), US social security numbers, IBANs, email addresses. In the question *and* in the
  answer.
- **Block** a short list of override phrases ("ignore previous instructions", "reveal your
  system prompt", "developer mode" ...).
Every rule has tests for what it must catch **and** for normal questions it must not touch.

## Why
- Fast (microseconds), free, deterministic, and explainable to an auditor line by line.
- Redaction keeps the service useful: staff paste card numbers; the question can still be answered.

## Consequences
- Rules miss clever paraphrases. They are the first layer, not the only one (ADR 0001). The next
  step, when the logs show it's needed, is a classifier (e.g. Amazon Bedrock Guardrails, Azure AI
  Content Safety, or an open-source model) behind the same function.
- New PII types (national IDs of other countries, phone numbers) need new rules and new tests.
