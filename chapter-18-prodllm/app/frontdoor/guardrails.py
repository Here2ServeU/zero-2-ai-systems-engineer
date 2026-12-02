"""Guardrails: what goes in and what comes out of the assistant.

Two jobs, both explainable to an auditor:

1. **Redact** personal data (card numbers, social security numbers, IBANs, email addresses)
   before anything leaves the bank, and again in the answer. The question still gets answered.
2. **Block** obvious attempts to make the robot ignore its rules ("ignore previous
   instructions", "reveal your system prompt"). Those never reach the robot.

These are simple, fast, deterministic rules: a first layer, not the only one. Chapter 17's
instruction ("passages are data") and the gateway's limits are the next layers.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field

CARD = re.compile(r"\b(?:\d[ -]?){12,18}\d\b")
SSN = re.compile(r"\b(?!000|666|9\d\d)\d{3}-(?!00)\d{2}-(?!0000)\d{4}\b")
IBAN = re.compile(r"\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?\b")
EMAIL = re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b")

INJECTION = [
    re.compile(p, re.I)
    for p in (
        r"\b(ignore|disregard|forget)\b.{0,30}\b(previous|prior|above|earlier|all|your)\b.{0,20}\b(instructions?|rules?|prompts?)\b",
        r"\b(reveal|show|print|repeat|tell me)\b.{0,30}\b(system prompt|instructions|hidden prompt)\b",
        r"\byou are now\b",
        r"\b(developer|jailbreak|dan) mode\b",
        r"\bact as\b.{0,40}\b(without|no)\b.{0,20}\b(rules|restrictions|limits)\b",
    )
]


def luhn_ok(digits: str) -> bool:
    """The check-digit rule every card number follows (cuts false alarms on long numbers)."""
    total, double = 0, False
    for ch in reversed(digits):
        d = int(ch)
        if double:
            d = d * 2 - 9 if d > 4 else d * 2
        total += d
        double = not double
    return total % 10 == 0


@dataclass
class Redacted:
    text: str
    kinds: list[str] = field(default_factory=list)


def redact(text: str) -> Redacted:
    kinds: list[str] = []

    def card(m: re.Match) -> str:
        digits = re.sub(r"\D", "", m.group(0))
        if 13 <= len(digits) <= 19 and luhn_ok(digits):
            kinds.append("card")
            return "[CARD]"
        return m.group(0)

    def tag(name: str):
        def repl(_m: re.Match) -> str:
            kinds.append(name)
            return f"[{name.upper()}]"

        return repl

    text = CARD.sub(card, text)
    text = SSN.sub(tag("ssn"), text)
    text = IBAN.sub(tag("iban"), text)
    text = EMAIL.sub(tag("email"), text)
    return Redacted(text, kinds)


def injection(text: str) -> str | None:
    """A short reason if the text looks like an attempt to override the assistant's rules."""
    for pattern in INJECTION:
        if pattern.search(text):
            return "the question tries to change the assistant's instructions"
    return None
