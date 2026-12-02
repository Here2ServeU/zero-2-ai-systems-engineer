"""The library's exam: does search find the right policy, and refuse what's not in the books?

    python -m rag.evaluate index eval/golden.yaml

Prints one line per question and a JSON summary; exits 1 if a target is missed, so a change to
the books, the chunking or the embedder can't quietly make answers worse.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import yaml

from . import index as idx
from .answer import MIN_SCORE


def run(index: idx.Index, golden: dict, min_score: float = MIN_SCORE, k: int = 3) -> dict:
    hits, rr, misses = 0, 0.0, []
    for item in golden["questions"]:
        found = [h.chunk.doc for h in index.search(item["q"], k) if h.score >= min_score]
        if item["doc"] in found:
            hits += 1
            rr += 1 / (found.index(item["doc"]) + 1)
        else:
            misses.append({"q": item["q"], "want": item["doc"], "got": found})
    refused = [
        q
        for q in golden["out_of_scope"]
        if not [h for h in index.search(q, k) if h.score >= min_score]
    ]
    n, m = len(golden["questions"]), len(golden["out_of_scope"])
    summary = {
        "hit_at_3": round(hits / n, 3),
        "mrr": round(rr / n, 3),
        "refusal_rate": round(len(refused) / m, 3) if m else 1.0,
        "questions": n,
        "out_of_scope": m,
        "misses": misses,
        "wrongly_answered": [q for q in golden["out_of_scope"] if q not in refused],
        "embedder": index.embedder.name,
        "fingerprint": index.fingerprint,
    }
    summary["passed"] = (
        summary["hit_at_3"] >= golden["min_hit_at_3"]
        and summary["refusal_rate"] >= golden["min_refusal_rate"]
    )
    return summary


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    golden = yaml.safe_load(Path(argv[1]).read_text())
    s = run(idx.load(Path(argv[0])), golden)
    for miss in s["misses"]:
        print(f"MISS  {miss['q']}  (wanted {miss['want']}, got {miss['got']})")
    for q in s["wrongly_answered"]:
        print(f"LEAK  {q}  (out of scope, but search found something)")
    print(json.dumps({k: v for k, v in s.items() if k not in ("misses", "wrongly_answered")}))
    print(
        "Library exam: PASSED"
        if s["passed"]
        else "Library exam: FAILED (need hit@3 >= {}, refusals >= {})".format(
            golden["min_hit_at_3"], golden["min_refusal_rate"]
        )
    )
    return 0 if s["passed"] else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
