"""Turn text into vectors (lists of numbers) so similar meanings end up close together.

Two embedders:

- ``hashing`` (default): no model to download, nothing to pay, runs anywhere. Words and word
  pairs are hashed into 2,048 slots and weighted by how rare they are in the library
  (TF-IDF). It matches *words*, not meaning: "cash over ten thousand" finds the CTR policy, a
  question with completely different words may not. The evaluation tells you when that's a
  problem.
- ``fastembed``: a small neural model (BAAI/bge-small-en-v1.5, ~70 MB, ONNX, CPU only) that
  matches meaning. Install ``fastembed`` and set EMBEDDER=fastembed; the image downloads the
  model at build time so pods never need the internet.
"""

from __future__ import annotations

import hashlib
import math
import re

import numpy as np

STOPWORDS = set(
    "a an and are as at be been by can do does for from has have how i if in is it its may must "
    "not of on or our should that the their them then there these they this to was we what when "
    "which who whom why will with within you your any all each every".split()
)
TOKEN = re.compile(r"[a-z0-9]+")

# A small thesaurus: words customers use -> the word the policies use. Search engines have
# done this for decades ("query expansion"). It's the cheapest fix when the evaluation shows
# questions missing because people say things differently from the documents.
SYNONYMS = {
    "open": "onboarding",
    "opening": "onboarding",
    "onboard": "onboarding",
    "account": "onboarding",
    "document": "documentation",
    "documents": "documentation",
    "paperwork": "documentation",
    "id": "identification",
    "identity": "identification",
    "passport": "identification",
    "tell": "disclose",
    "inform": "disclose",
    "warn": "disclose",
    "reported": "sar",
    "report": "sar",
    "keep": "retain",
    "kept": "retain",
    "store": "retain",
    "retention": "retain",
    "retained": "retain",
    "deadline": "day",
    "fast": "day",
    "quickly": "day",
    "soon": "day",
    "long": "year",
    "cash": "cash",
    "deposit": "cash",
    "withdrawal": "cash",
    "sanction": "sanction",
    "ofac": "sanction",
    "watchlist": "sanction",
    "blacklist": "sanction",
    "politician": "pep",
    "politically": "pep",
    "pep": "pep",
    "ai": "model",
    "algorithm": "model",
    "ml": "model",
    "approve": "validated",
    "approval": "validated",
    "risky": "risk",
    "dangerous": "risk",
    "suspicious": "suspicious",
    "laundering": "aml",
    "splitting": "structuring",
    "split": "structuring",
    "smurfing": "structuring",
    "regulator": "regulator",
    "audit": "auditability",
    "auditor": "auditability",
    "alert": "alert",
    "alarm": "alert",
    "unusual": "anomaly",
    "strange": "anomaly",
    "abroad": "geographic",
}


def tokens(text: str) -> list[str]:
    out = []
    for t in TOKEN.findall(text.lower()):
        if t in STOPWORDS:
            continue
        t = SYNONYMS.get(t, t)
        if len(t) > 4 and t.endswith("s") and not t.endswith("ss"):
            t = t[:-1]  # "requirements" and "requirement" are the same word here
        out.append(t)
    return out


def features(text: str) -> list[str]:
    words = tokens(text)
    return words + [f"{a}_{b}" for a, b in zip(words, words[1:], strict=False)]


class HashingEmbedder:
    name = "hashing"

    def __init__(self, dim: int = 2048, idf: np.ndarray | None = None):
        self.dim = dim
        self.idf = idf if idf is not None else np.ones(dim, dtype=np.float32)

    def _slot(self, feature: str) -> tuple[int, float]:
        h = int.from_bytes(hashlib.blake2b(feature.encode(), digest_size=8).digest(), "big")
        return h % self.dim, 1.0 if (h >> 63) & 1 else -1.0

    def _counts(self, text: str) -> np.ndarray:
        v = np.zeros(self.dim, dtype=np.float32)
        for f in features(text):
            slot, sign = self._slot(f)
            v[slot] += sign
        return v

    def fit(self, texts: list[str]) -> HashingEmbedder:
        """Learn how rare each slot is across the library (inverse document frequency)."""
        df = np.zeros(self.dim, dtype=np.float32)
        for t in texts:
            df += self._counts(t) != 0
        self.idf = np.log((1 + len(texts)) / (1 + df)).astype(np.float32) + 1.0
        return self

    def embed(self, texts: list[str]) -> np.ndarray:
        rows = []
        for t in texts:
            c = self._counts(t)
            v = np.sign(c) * np.log1p(np.abs(c)) * self.idf  # sublinear term frequency x rarity
            n = float(np.linalg.norm(v))
            rows.append(v / n if n else v)
        return np.vstack(rows).astype(np.float32)


class FastEmbedEmbedder:  # pragma: no cover - needs the model download; exercised in the image
    name = "fastembed"
    model_name = "BAAI/bge-small-en-v1.5"

    def __init__(self):
        from fastembed import TextEmbedding

        self.model = TextEmbedding(self.model_name)

    def fit(self, texts):
        return self

    def embed(self, texts):
        v = np.array(list(self.model.embed(texts)), dtype=np.float32)
        return v / np.linalg.norm(v, axis=1, keepdims=True)


def cosine_top_k(matrix: np.ndarray, query: np.ndarray, k: int) -> list[tuple[int, float]]:
    scores = matrix @ query
    order = np.argsort(-scores)[:k]
    return [(int(i), float(scores[i])) for i in order if not math.isnan(scores[i])]
