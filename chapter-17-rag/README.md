# Chapter 17: The Library (RAG)

4 stages · the first two are free, on your laptop

> **Core idea:** Find the page first. Then answer, and show the page.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** What does the desk count? *(Words in, words out, and the cost.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 17** in the book. Block **11 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.17.0`. Asks the robot only through [Chapter 16](../chapter-16-llm)'s translator's desk, on the [Chapter 10](../chapter-10-kubernetes) platform.

> No API key needed: the practice provider (Chapter 16) answers from the passages it's given.
> With a key, `make local PROVIDER=anthropic` gives real answers; the key goes to the gateway only.

## The story

The robot from Chapter 16 has read most of the internet, but not **your bank's** rule book. Ask
it about your policies and it will answer confidently anyway, sometimes wrongly.

A **library** fixes that (this is **RAG**, retrieval-augmented generation):

1. **Cut** the rule book into passages of a few sentences.
2. **Index** them: turn every passage into a list of numbers (a vector), so similar text has
   similar numbers.
3. **Search**: turn the question into numbers too, and find the closest passages.
4. **Ask with the pages**: send the robot only those passages, with the rule "answer only from
   these, cite them, say you don't know otherwise".
5. **Refuse early**: if no passage is close enough, answer "I don't know" yourself.
6. **Exam**: a list of real questions and the right policy for each. Search must keep passing it.

```text
 question ─▶ search the index (in the image) ─▶ best passages ≥ 0.08? ── no ──▶ "I don't know" (free)
                                                      │ yes
                                                      ▼
              llm-api (Chapter 16) ◀── "answer ONLY from [1] [2] [3], cite them"
                      │
                      ▼
                 answer + sources + cited
```

**Your station:** let the robot read your own books. It's block 11 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Search** the bank's own rules
2. **Answer** only from those pages
3. **Say** "I don't know" when there's no page

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** (search and the exam need only Python; the robot can be the practice one) |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

A member of staff asks a compliance question. The library finds the right page of the bank's
policies, hands it to the robot with strict instructions, and returns the answer **with the
page it came from**. Asked about pancakes, it says "I don't know" without even asking the robot.

```text
$ make ask Q="Can we tell a customer we reported them?"
{
    "cited": ["aml-reporting#1"],
    "refused": false,
    "sources": [
        {"n": 1, "id": "aml-reporting#1", "title": "Anti-Money-Laundering (AML) Reporting", "score": 0.3532},
        {"n": 2, "id": "aml-reporting#0", "title": "Anti-Money-Laundering (AML) Reporting", "score": 0.2806},
        {"n": 3, "id": "currency-transaction-reporting#0", "title": "Currency Transaction Reporting", "score": 0.089}
    ],
    "text": "The institution must not disclose to the customer that a SAR has been filed (\"no tipping off\"). [1]",
    "top_score": 0.3532,
    "usage": {"input_tokens": 378, "output_tokens": 24}
}
$ make ask Q="Give me a recipe for pancakes."
    "refused": true,
    "text": "I can't find that in the bank's policies, so I won't guess. Please ask the compliance team."
```

*(The answer above is from the free practice provider, which repeats the best sentence. A real
provider writes its own sentence from the same passages.)*

```text
THE FRAUD-CHECK BANK                     blocks built: 11 of 12
  [07] ... [16] ......................... built
  [17 Library]  <-- you are here (lit)
  [18 Open-for-business sign] ........... next (the capstone)
```

---

## New words

| Word | Plain words |
|---|---|
| **RAG (retrieval-augmented generation)** | Find the right text first, then let the robot answer from it. |
| **Chunk (passage)** | A few whole sentences cut from a document. |
| **Embedding (vector)** | A list of numbers that stands for a piece of text. |

<details>
<summary>More words, for later in this chapter</summary>

- **Vector search**: find the vectors closest to the question's vector (cosine similarity).
- **TF-IDF**: weigh words by how often they appear here and how rare they are overall.
- **Grounded answer / citation**: an answer that comes from (and points to) the given passages.
- **hit@3**: share of exam questions whose right policy is in the top 3 results.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** search and the exam with nothing but Python, then the whole library with Chapter 16's
desk behind it. Free.

### SEE IT

```text
$ make eval
MISS  What documents do I need to open an account?  (wanted kyc-requirements, got ['customer-due-diligence', 'customer-due-diligence'])
MISS  What happens to an alert after it is raised?  (wanted transaction-monitoring, got [])
{"hit_at_3": 0.895, "mrr": 0.895, "refusal_rate": 1.0, "questions": 19, "out_of_scope": 4, "embedder": "hashing", ...}
Library exam: PASSED
```

Two honest misses: those questions use words the policies don't. You'll fix one.

### UNDERSTAND IT

| File | Job |
|---|---|
| `app/corpus/*.md` | the books: eight practice policies for an imaginary bank |
| `app/rag/corpus.py` | cut each book into passages of whole sentences, one sentence of overlap |
| `app/rag/embed.py` | text → vector: hashed words and word pairs, TF-IDF weights, a small thesaurus |
| `app/rag/index.py` | build, save, load and search the index |
| `app/rag/answer.py` | refuse early, or send the passages to the gateway and collect citations |
| `app/rag/evaluate.py` + `app/eval/golden.yaml` | the exam: hit@3, MRR, refusals |
| `app/rag/api.py` | `/ask`, `/ready` (which index), `/metrics` |

Why a hashing embedder and not a neural model? [ADR 0002](docs/adr/0002-hashing-first-then-measure.md).

### BUILD IT

**Guess first:** 19 questions about the bank's rules. How many will search get wrong?

**Do it by hand first.** These are the commands `make index`, `make search`, `make eval`,
`make local` and `make ask` run:

```bash
cd chapter-17-rag
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
cd app
../.venv/bin/python -m rag.index build corpus index                     # "Indexed 13 passages (hashing, ...)"
../.venv/bin/python -m rag.index search index "How fast must we file a SAR?"   # search only, no robot
../.venv/bin/python -m rag.evaluate index eval/golden.yaml              # the exam
cd ..
docker compose -f stage-1-local/docker-compose.yml up -d --build --wait  # library + Chapter 16's desk (free)
curl -s -X POST localhost:8017/ask -H 'Content-Type: application/json' -d '{"question":"How fast must we file a SAR?"}'
```

Next time, `make index`, `make search Q="..."`, `make eval`, `make local` and `make ask Q="..."`
do this for you.

**You do: fix a miss.** `What documents do I need to open an account?` finds due diligence, not
KYC. The KYC policy says documents are **required**; the question says **need**. In
`app/rag/embed.py`, add `"need": "required",` to `SYNONYMS` and run `make eval`. hit@3 should go
from 0.895 to 0.947. Did anything else get worse? (That's why the exam exists.) Then decide: keep
the entry (and add the question's twin to the exam), or take it out.

### CHECK IT

**Green result:** `Library exam: PASSED`, and `make ask` returns `cited` for a policy question
and `"refused": true` for pancakes.

### Stuck?

| You see | Fix |
|---|---|
| `Library exam: FAILED` | Read the `MISS` / `LEAK` lines. Fix the book or the thesaurus; don't just lower the bar. |
| `gateway unreachable` (502) | The desk isn't up: `docker compose -f stage-1-local/docker-compose.yml ps`. |

### REMEMBER IT

*Why does the library refuse without asking the robot, instead of letting the robot decide?*

---

## Stage 2 — Make it cloud-ready

**Goal:** the exam and the tests as gates, and an image that carries its own index.

### SEE IT

```text
$ make check
16 passed ... TOTAL 98%
Library exam: PASSED
  SUCCESS                          <- the two library alerts pass their tests
[OK] rag-api renders with: stage-2-cloud-ready/values.yaml ...
Stage 2 checks: GREEN
```

### UNDERSTAND IT

- **The index is built inside the image** (`app/Dockerfile`), so every copy answers from exactly
  the same books, and rolling back the image rolls back the books ([ADR 0001](docs/adr/0001-index-inside-the-image.md)).
- **The exam is a gate**: `make check` (and CI) fail if hit@3 drops below 0.85 or any
  out-of-scope question gets an answer.
- **Passages are data, not orders**: the instruction tells the robot to ignore instructions inside
  them, and citations to passages that weren't sent are dropped ([ADR 0003](docs/adr/0003-refuse-before-asking.md)).
- **No key, no Ingress**: `make check` fails if the library's chart ever mentions an `_API_KEY`
  or gets a public entrance.

### BUILD IT

**Do it by hand first.** The main commands `make check` runs (after `make index`):

```bash
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest && ../.venv/bin/pip-audit -r requirements.txt)
(cd app && ../.venv/bin/python -m rag.evaluate index eval/golden.yaml)
helm template rag-api ../chapter-10-kubernetes/helm/zero2ai-app -f stage-2-cloud-ready/values.yaml \
  --set image.repository=example/rag-api --set image.tag=check | kubeconform -strict -summary -ignore-missing-schemas
docker build -t zero2ai-rag-api:ch17-local app                         # optional: the index is built inside
```

Next time, `make check` (and `make image`) do this for you.

**You do:** set `min_hit_at_3: 0.95` in `app/eval/golden.yaml` and run `make check`. What stops
the build? That's the gate a policy change has to pass. Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*A colleague rewrote a policy and now the library answers worse. Where would you see it before
customers do?*

---

## Stage 3 — Ship it

**Goal:** the library on EKS next to Chapter 16's desk, inside the cluster only.

### BUILD IT (AWS, the main path)

**Do it by hand first.** The main commands behind `make build`, `make ship` and `make test`:

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/rag-api:$(git rev-parse --short HEAD)
aws ecr get-login-password | docker login --username AWS --password-stdin "${IMAGE%%/*}"
docker build --platform linux/amd64 -t "$IMAGE" app && docker push "$IMAGE"      # the index is built in here
helm upgrade --install rag-api ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" --wait --atomic
kubectl -n zero2ai port-forward svc/rag-api 8017:80 &
curl -s -X POST localhost:8017/ask -H 'Content-Type: application/json' -d '{"question":"How fast must we file a SAR?"}'
kill %1
```

Chapter 16's gateway must be running (`cd ../chapter-16-llm && make build ship`); `make ship`
here deploys it with the free practice provider if it isn't. Next time, `make build ship test`
does all of this for you.

**You do:** follow one question through both apps. Send `-H 'X-Request-ID: trace-me'` with your
`curl`, then `kubectl -n zero2ai logs deploy/rag-api | grep trace-me` and the same for `llm-api`.
What does each log say, and what does neither say?

### BUILD IT (Azure or Google Cloud alternative)

[stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Index (big libraries) | pgvector on RDS / OpenSearch | Azure AI Search | Vertex AI Vector Search / AlloyDB pgvector |
| Managed RAG | Bedrock Knowledge Bases | AI Search + AI Foundry "on your data" | Vertex AI RAG Engine |

### CHECK IT

**Green result:** `make test` prints `helm test passed`, one answer with `cited`, and one
`"refused": true`.

### REMEMBER IT

*The library has no LLM key. How does it get answers from the robot?*

---

## Stage 4 — Harden it

**Goal:** a library that stays up, stays private, and tells you when it fails or keeps saying
"I don't know".

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Highly available** | 2–4 copies (HPA), PDB, zone spread; each copy has the whole index, so any copy can answer | `stage-4-harden/values.yaml` |
| **Secure** | No Ingress, NetworkPolicy, no key; passages treated as data; questions capped at 1,000 characters; no questions in logs | values, `api.py`, ADR 0003 |
| **Reliable** | Refuse below `RAG_MIN_SCORE`; the exam gates every change to books or search | `answer.py`, `eval/` |
| **Cost-efficient** | Refusals cost nothing; `RAG_TOP_K` passages and 300 output tokens per answer | values, [cost](docs/cost.md) |
| **Observable** | `RagGatewayErrors`, `RagRefusingTooMuch` (promtool-tested), `rag_retrieval_top_score` histogram, request IDs across apps | `stage-4-harden/`, [runbook](docs/runbook.md) |

### BUILD IT

**Do it by hand first.** `make harden` is Stage 3's `helm upgrade` with
`-f stage-4-harden/values.yaml` added. Then:

```bash
kubectl -n zero2ai get hpa,pdb,networkpolicy,prometheusrule -l app.kubernetes.io/instance=rag-api
```

Next time, `make harden` does this for you.

**You do:** ask ten questions that aren't in the books, then look at the refusal rate in
Prometheus: `sum(rate(rag_requests_total{outcome="refused"}[5m])) / sum(rate(rag_requests_total[5m]))`.
What would `RagRefusingTooMuch` be telling the compliance team?

### CHECK IT

**Green result:** the HPA, PDB, NetworkPolicy and PrometheusRule exist for `rag-api`.

### Clean up

```bash
make down
cd ../chapter-16-llm && make down
cd ../chapter-10-kubernetes && make platform-down
```

### REMEMBER IT

*Name two things the library does so the robot can't invent a compliance answer.*

---

## Break it, then fix it

The library says "I don't know" when no page is close enough. Take that rule away for one exam:

```bash
cd app && RAG_MIN_SCORE=0 ../.venv/bin/python -m rag.evaluate index eval/golden.yaml; cd ..
```

**You should see:**

```text
LEAK  Give me a recipe for pancakes.  (out of scope, but search found something)
...
Library exam: FAILED
```

Now it finds a "page" in the bank's rules for pancakes. That's how a robot starts making things up. Run `make eval`. The rule is
back, and so is `PASSED`.

## Lab

**Your job:** make it yours.

1. **A new book.** Add `app/corpus/09-complaints.md` and three exam questions for it. Does the
   exam still pass?
2. **Neural search.** `docker build --build-arg EMBEDDER=fastembed ...` and run the exam inside the
   container. Which misses disappear? Re-tune `RAG_MIN_SCORE`.
3. **Check the citations.** Add a test that fails if the answer's cited passage doesn't contain
   the key number (e.g. "30" for the SAR deadline).

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make eval` | `Library exam: PASSED` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | one answer with `cited`, one `"refused": true` |
| 4 | `make harden` | HPA, PDB, NetworkPolicy, PrometheusRule for `rag-api` |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `Library exam: FAILED` | Read the `MISS` lines; add a thesaurus entry or fix the book; never lower the bar without a reason. |
| `gateway unreachable` | Chapter 16's `llm-api` isn't running (`make ship` deploys it). |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Why refuse before asking the robot?
2. Someone rewrites a policy, and answers get worse. What tells you first?

<details><summary>Answers</summary>

1. The robot may guess. A refusal is free, and it's honest.
2. The library exam. It fails before customers see it.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "A library beats a robot's memory because..."

## What you just learned

- **RAG** end to end: chunking, embeddings, vector search, grounded prompts, citations.
- **Evaluation as a gate** (hit@3, MRR, refusals) for every change to books or search.
- **Refusing early** and treating retrieved text as **data, not instructions**.
- Shipping an **index inside the image** and keeping LLM keys out of the app.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**Your AI shows the page its answer came from.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 18: The Open-for-Business Sign (Capstone)](../chapter-18-prodllm/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
