from pathlib import Path

import pytest

from rag import index

CORPUS = Path(__file__).resolve().parents[1] / "corpus"
GOLDEN = Path(__file__).resolve().parents[1] / "eval" / "golden.yaml"


@pytest.fixture(scope="session")
def built():
    return index.build(CORPUS)
