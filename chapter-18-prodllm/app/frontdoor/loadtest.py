"""A small load test: many questions at once, then the numbers that matter.

    python -m frontdoor.loadtest BASE_URL KEY [requests] [threads]

Mixes questions so some are answered from the cache and some go to the library. Standard
library only. For real capacity tests use a tool like k6 or Locust; this is for game days.
"""

from __future__ import annotations

import statistics
import sys
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

from .demo import call

QUESTIONS = [
    "How fast must we file a SAR?",
    "How often are screening lists refreshed?",
    "Which customers need enhanced due diligence?",
    "Do cash deposits over 10,000 dollars need a report?",
    "How often must a fraud model be revalidated?",
    "Give me a recipe for pancakes.",
]


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    base, key = argv[0].rstrip("/"), argv[1]
    total = int(argv[2]) if len(argv) > 2 else 200
    threads = int(argv[3]) if len(argv) > 3 else 8

    def one(i: int) -> tuple[int, float, bool]:
        t0 = time.perf_counter()
        status, body = call(base, key, f"{QUESTIONS[i % len(QUESTIONS)]} (#{i % 40})")
        return status, time.perf_counter() - t0, bool(body.get("cached"))

    t0 = time.perf_counter()
    with ThreadPoolExecutor(threads) as pool:
        results = list(pool.map(one, range(total)))
    elapsed = time.perf_counter() - t0
    times = sorted(r[1] for r in results)
    print(f"{total} requests, {threads} at a time, {elapsed:.1f} s ({total / elapsed:.1f}/s)")
    print("status:", dict(Counter(r[0] for r in results)), " cached:", sum(r[2] for r in results))
    p50, p95 = statistics.median(times), times[int(0.95 * (len(times) - 1))]
    print(f"p50 {p50 * 1000:.0f} ms   p95 {p95 * 1000:.0f} ms")
    return 0 if all(r[0] < 500 for r in results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
