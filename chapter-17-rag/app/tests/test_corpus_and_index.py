import numpy as np
import pytest

from rag import corpus, embed, index
from tests.conftest import CORPUS


def test_every_book_has_a_title_and_whole_sentence_chunks():
    docs = corpus.load_docs(CORPUS)
    assert len(docs) == 8 and all(title for _, title, _ in docs)
    for c in corpus.load_chunks(CORPUS):
        assert c.text.endswith((".", ")", '"')), c.id  # never cut mid-sentence
        assert len(c.text) <= 600


def test_chunking_overlaps_one_sentence():
    body = " ".join(f"Sentence number {i} is here." for i in range(20))
    parts = corpus.chunk("d", "T", body, max_chars=100)
    assert len(parts) > 3 and parts[0].id == "d#0"
    first_last = parts[0].text.split(". ")[-1]
    assert parts[1].text.startswith(first_last.rstrip("."))


def test_bad_corpus_files_are_refused(tmp_path):
    with pytest.raises(ValueError, match="no documents"):
        corpus.load_docs(tmp_path)
    (tmp_path / "01-x.md").write_text("no title line\n")
    with pytest.raises(ValueError, match="must start"):
        corpus.load_docs(tmp_path)


def test_tokens_drop_stopwords_merge_plurals_and_synonyms():
    assert embed.tokens("What are the requirements?") == ["requirement"]
    assert embed.tokens("open an account") == ["onboarding", "onboarding"]
    assert "disclose" in embed.tokens("Can we tell the customer?")


def test_vectors_are_unit_length_and_similar_text_scores_higher(built):
    assert np.allclose(np.linalg.norm(built.vectors, axis=1), 1.0, atol=1e-5)
    best = built.search("cash transactions over 10,000 dollars", 1)[0]
    assert best.chunk.doc == "currency-transaction-reporting" and best.score > 0.15


def test_save_and_load_give_the_same_answers(built, tmp_path):
    index.save(built, tmp_path)
    again = index.load(tmp_path)
    assert again.fingerprint == built.fingerprint and len(again.chunks) == len(built.chunks)
    q = "How often must risk ratings be reviewed?"
    assert [h.chunk.id for h in again.search(q)] == [h.chunk.id for h in built.search(q)]


def test_unknown_embedder_is_refused():
    with pytest.raises(ValueError, match="EMBEDDER"):
        index.build(CORPUS, "magic")


def test_cli(tmp_path, capsys):
    assert index.main(["build", str(CORPUS), str(tmp_path)]) == 0
    assert index.main(["search", str(tmp_path), "SAR deadline"]) == 0
    assert "aml-reporting" in capsys.readouterr().out
    assert index.main([]) == 2
