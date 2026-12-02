"""Read the library's books (corpus/*.md) and cut them into passages (chunks)."""

from __future__ import annotations

import re
from dataclasses import asdict, dataclass
from pathlib import Path

SENTENCE_END = re.compile(r"(?<=[.!?])\s+(?=[A-Z(\"'])")


@dataclass(frozen=True)
class Chunk:
    id: str  # "<doc>#<n>", stable as long as the file doesn't change
    doc: str
    title: str
    text: str

    def to_dict(self) -> dict:
        return asdict(self)


def load_docs(folder: Path) -> list[tuple[str, str, str]]:
    """(doc id, title, body) for every corpus/*.md except README.md, sorted by file name."""
    docs = []
    for path in sorted(folder.glob("*.md")):
        if path.name.lower() == "readme.md":
            continue
        lines = path.read_text(encoding="utf-8").strip().splitlines()
        if not lines or not lines[0].startswith("# "):
            raise ValueError(f"{path.name} must start with '# Title'")
        doc_id = re.sub(r"^\d+-", "", path.stem)
        docs.append(
            (doc_id, lines[0][2:].strip(), " ".join(x.strip() for x in lines[1:] if x.strip()))
        )
    if not docs:
        raise ValueError(f"no documents in {folder}")
    return docs


def chunk(
    doc_id: str, title: str, body: str, max_chars: int = 500, overlap: int = 1
) -> list[Chunk]:
    """Whole sentences per chunk, up to max_chars, repeating `overlap` sentences between chunks.

    Cutting in the middle of a sentence splits facts in two; whole sentences keep them together.
    The title is kept with every chunk, so a passage still says what it is about.
    """
    sentences = [s.strip() for s in SENTENCE_END.split(body) if s.strip()]
    chunks, current = [], []
    for sentence in sentences:
        if current and len(" ".join([*current, sentence])) > max_chars:
            chunks.append(current)
            current = current[-overlap:] if overlap else []
        current.append(sentence)
    if current:
        chunks.append(current)
    return [Chunk(f"{doc_id}#{i}", doc_id, title, " ".join(c)) for i, c in enumerate(chunks)]


def load_chunks(folder: Path, max_chars: int = 500) -> list[Chunk]:
    return [c for doc in load_docs(folder) for c in chunk(*doc, max_chars=max_chars)]
