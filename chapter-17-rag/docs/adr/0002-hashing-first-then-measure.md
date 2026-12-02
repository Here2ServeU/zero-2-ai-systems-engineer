# ADR 0002: Start with a hashing embedder and a thesaurus; let the exam decide when to upgrade

**Status:** Accepted · **Chapter:** 17

## Decision
The default embedder hashes words and word pairs into 2,048 slots, weighted by rarity (TF-IDF),
with a small thesaurus mapping customers' words to the policies' words. A neural embedder
(`EMBEDDER=fastembed`, BAAI/bge-small-en-v1.5) is one build argument away. The library exam
(`eval/golden.yaml`, `make eval`) must pass either way: hit@3 ≥ 0.85 and every out-of-scope
question refused.

## Why
- Free, fast, no model download, works offline and in every CI runner.
- Explainable: a learner can see why a passage matched (shared words).
- The exam, not a feeling, decides when it's not good enough. Today it scores hit@3 = 0.895 with
  two honest misses (paraphrases with no shared words), shown by `make eval`.

## Consequences
- Paraphrases with no shared words can miss. The fixes, cheapest first: add the question to the
  exam, add a thesaurus entry, or switch to `fastembed` (adds ~100 MB of onnxruntime to the image).
- `RAG_MIN_SCORE` (0.08) is tuned for this embedder. A different embedder needs it re-tuned
  against the exam.
