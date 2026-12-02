import json

import httpx
import pytest
import yaml

from rag import answer, api, evaluate
from tests.conftest import GOLDEN


def gateway(status=200, text="Within 30 calendar days of detection [1].", seen=None):
    def handler(req):
        if seen is not None:
            seen.append(json.loads(req.content))
        return httpx.Response(
            status, json={"text": text, "usage": {"input_tokens": 300, "output_tokens": 20}}
        )

    return httpx.Client(transport=httpx.MockTransport(handler))


def test_the_library_exam_passes(built):
    s = evaluate.run(built, yaml.safe_load(GOLDEN.read_text()))
    assert s["passed"], s
    assert s["refusal_rate"] == 1.0 and s["hit_at_3"] >= 0.85


def test_answer_cites_and_sends_only_passages(built):
    seen = []
    a = answer.ask("How fast must we file a SAR?", built, "http://gw", gateway(seen=seen))
    assert not a.refused and a.cited == ["aml-reporting#0"]
    assert a.sources[0]["id"] == "aml-reporting#0" and a.usage["input_tokens"] == 300
    sent = seen[0]
    assert "ONLY the numbered passages" in sent["system"]
    assert sent["messages"][0]["content"].startswith("Passages:\n[1]")
    assert sent["max_tokens"] == 300


def test_out_of_scope_is_refused_without_calling_the_robot(built):
    seen = []
    a = answer.ask("Give me a recipe for pancakes.", built, "http://gw", gateway(seen=seen))
    assert a.refused and a.text == answer.REFUSAL and seen == []


def test_citations_outside_the_passages_are_ignored(built):
    a = answer.ask(
        "How fast must we file a SAR?", built, "http://gw", gateway(text="See [9] and [2].")
    )
    assert len(a.cited) == 1


def test_gateway_problems_become_gateway_errors(built):
    with pytest.raises(answer.GatewayError, match="HTTP 502"):
        answer.ask("How fast must we file a SAR?", built, "http://gw", gateway(status=502))

    def down(_req):
        raise httpx.ConnectError("refused")

    with pytest.raises(answer.GatewayError, match="unreachable"):
        answer.ask(
            "How fast must we file a SAR?",
            built,
            "http://gw",
            httpx.Client(transport=httpx.MockTransport(down)),
        )


def test_api(built):
    web = api.create_app(built, gateway(), "http://gw").test_client()
    assert web.get("/ready").get_json()["passages"] == len(built.chunks)
    r = web.post(
        "/ask", json={"question": "How fast must we file a SAR?"}, headers={"X-Request-ID": "r1"}
    )
    assert r.status_code == 200 and r.get_json()["cited"] == ["aml-reporting#0"]
    assert r.headers["X-Request-ID"] == "r1"
    assert web.post("/ask", json={"question": "Write a poem about the sea."}).get_json()["refused"]
    assert web.post("/ask", json={}).status_code == 422
    assert web.post("/ask", json={"question": "x" * 1001}).status_code == 422
    metrics = web.get("/metrics").get_data(as_text=True)
    assert (
        'rag_requests_total{outcome="answered"}' in metrics
        and "rag_retrieval_top_score_bucket" in metrics
    )
    assert web.get("/health").status_code == 200


def test_api_reports_a_broken_gateway_as_502(built):
    web = api.create_app(built, gateway(status=503), "http://gw").test_client()
    assert web.post("/ask", json={"question": "How fast must we file a SAR?"}).status_code == 502


def test_evaluate_cli(built, tmp_path, capsys):
    from rag import index

    index.save(built, tmp_path)
    assert evaluate.main([str(tmp_path), str(GOLDEN)]) == 0
    assert "Library exam: PASSED" in capsys.readouterr().out
    strict = yaml.safe_load(GOLDEN.read_text()) | {"min_hit_at_3": 1.0}
    (tmp_path / "strict.yaml").write_text(yaml.safe_dump(strict))
    assert evaluate.main([str(tmp_path), str(tmp_path / "strict.yaml")]) == 1
    assert evaluate.main([]) == 2
