"""The library's card catalogue: every passage, its vector, and a way to search them.

    python -m rag.index build corpus index      # cut, embed, save (index/vectors.npz + chunks.json)
    python -m rag.index search index "question" # try a search

The index is built once (when the image is built) and shipped inside the image, so every copy
of the app has exactly the same catalogue, tied to one version of the code. See docs/adr/0001.
"""

from __future__ import annotations

import hashlib
import json
import sys
from dataclasses import dataclass
from pathlib import Path

import numpy as np

from .corpus import Chunk, load_chunks
from .embed import FastEmbedEmbedder, HashingEmbedder, cosine_top_k


@dataclass
class Hit:
    chunk: Chunk
    score: float


class Index:
    def __init__(self, chunks: list[Chunk], vectors: np.ndarray, embedder, fingerprint: str):
        self.chunks, self.vectors, self.embedder, self.fingerprint = (
            chunks,
            vectors,
            embedder,
            fingerprint,
        )

    def search(self, question: str, k: int = 3) -> list[Hit]:
        q = self.embedder.embed([question])[0]
        return [Hit(self.chunks[i], s) for i, s in cosine_top_k(self.vectors, q, k)]


def _embedder(name: str):
    if name == "hashing":
        return HashingEmbedder()
    if name == "fastembed":
        return FastEmbedEmbedder()
    raise ValueError(f"EMBEDDER must be hashing or fastembed, got {name!r}")


def _passage(c: Chunk) -> str:
    return f"{c.title}. {c.text}"


def build(corpus: Path, embedder_name: str = "hashing") -> Index:
    chunks = load_chunks(corpus)
    texts = [_passage(c) for c in chunks]
    emb = _embedder(embedder_name).fit(texts)
    digest = hashlib.sha256("\n".join(texts).encode()).hexdigest()[:12]
    return Index(chunks, emb.embed(texts), emb, digest)


def save(index: Index, folder: Path) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    extra = {"idf": index.embedder.idf} if isinstance(index.embedder, HashingEmbedder) else {}
    np.savez_compressed(folder / "vectors.npz", vectors=index.vectors, **extra)
    (folder / "chunks.json").write_text(
        json.dumps(
            {
                "embedder": index.embedder.name,
                "fingerprint": index.fingerprint,
                "chunks": [c.to_dict() for c in index.chunks],
            },
            indent=1,
        )
    )


def load(folder: Path) -> Index:
    meta = json.loads((folder / "chunks.json").read_text())
    arrays = np.load(folder / "vectors.npz")
    if meta["embedder"] == "hashing":
        emb = HashingEmbedder(idf=arrays["idf"])
    else:
        emb = _embedder(meta["embedder"])
    return Index([Chunk(**c) for c in meta["chunks"]], arrays["vectors"], emb, meta["fingerprint"])


def main(argv: list[str]) -> int:
    import os

    if argv[:1] == ["build"] and len(argv) == 3:
        idx = build(Path(argv[1]), os.environ.get("EMBEDDER", "hashing"))
        save(idx, Path(argv[2]))
        print(
            f"Indexed {len(idx.chunks)} passages "
            f"({idx.embedder.name}, fingerprint {idx.fingerprint})"
        )
        return 0
    if argv[:1] == ["search"] and len(argv) == 3:
        for hit in load(Path(argv[1])).search(argv[2]):
            print(f"{hit.score:.3f}  {hit.chunk.id:<34} {hit.chunk.text[:70]}...")
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
