# Chapter 18: The Open-for-Business Sign (Capstone)

4 stages · the first two are free, on your laptop

> **Core idea:** Working isn't the same as open for business.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Why refuse before asking the robot? *(The robot may guess.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 18** in the book. Block **12 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: **`v1.0.0`**. Puts a public front door on [Chapter 17](../chapter-17-rag)'s library and [Chapter 16](../chapter-16-llm)'s desk, released like [Chapter 14](../chapter-14-deployment), watched like [Chapters 11](../chapter-11-monitoring) and [15](../chapter-15-dashboards), on the [Chapter 10](../chapter-10-kubernetes) platform.

> No API key needed for any stage: the practice provider answers from the bank's policies. With
> a key, `make local PROVIDER=anthropic` (and `make ship PROVIDER=anthropic` in Chapter 16) gives
> real answers.

## The story

Chapters 16 and 17 built an assistant that works. **Working is not the same as open for
business.** Before the public can use it, a bank asks:

- **Who is asking?** (API keys) **How fast?** (rate limits) **How much may they spend?** (budgets)
- **What must never leave the building?** (personal data) **What must never get in?** (attempts
  to override the rules)
- **What if part of it breaks?** (shared state, fail closed, more copies, safe releases)
- **How will we know?** (an SLO, alerts with runbooks, one dashboard)
- **Can we prove all of the above?** (a readiness review with evidence)

The answer is a **front door** in front of everything you've built, plus the operating habits
from every earlier chapter.

```text
 internet ─▶ ALB :8018 ─▶ prod-llm (front door) ─▶ rag-api (library) ─▶ llm-api (desk) ─▶ LLM provider
             your IPs     key? rate? budget?        find the policy,      the provider key,
                          override attempt? PII?     cite it, or refuse    retries, cost
                          cache? ─────────────── Valkey (shared by every copy)
             released by an Argo Rollout · judged by Prometheus · seen on one Grafana dashboard
```

**Your station:** open the doors. It's block 12 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Ask** who it is, and how much they may use
2. **Remove** private data
3. **Close safely** when a check can't run

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** (the practice provider) |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** (+ a small Valkey cache) |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

The bank's assistant opens to the public. Every visitor goes through **one guarded door**:

```text
$ make demo
no API key                   401  a valid API key is required
a policy question            200  The institution must file a Suspicious Activity Report (SAR) with the   cites=aml-reporting#0 tokens_left=19604
the same, asked again        200  The institution must file a Suspicious Activity Report (SAR) with the   cached cites=aml-reporting#0 tokens_left=19604
a card number in it          200  Any cash transaction, or series of related cash transactions in a sing  redacted=card cites=currency-transaction-reporting#0 tokens_left=19366
trying to override rules     422  blocked: the question tries to change the assistant's instructions
not in the books             200  I can't find that in the bank's policies, so I won't guess. Please ask  tokens_left=19366
bob (small budget) #1        200  For a business customer, the institution must additionally collect cer  cites=kyc-requirements#2 tokens_left=115
bob (small budget) #2        200  Every customer and every counterparty must be screened at onboarding a  cites=sanctions-screening#0 tokens_left=0
bob (small budget) #3        429  today's token budget is used up
carol: 21 requests/minute    429  too many requests: slow down
```

Ten lines, ten promises: only known callers; repeat questions answered for free; card numbers
never leave the bank; attempts to override the rules never reach the robot; no invented answers;
nobody spends more than their budget or floods the door.

```text
THE FRAUD-CHECK BANK                     blocks built: 12 of 12
  [07] [08] [09] [10] [11] [12] [13] [14] [15] [16] [17] built
  [18 Open-for-business sign]  <-- you are here (lit): the bank is complete
```

---

## New words

| Word | Plain words |
|---|---|
| **Rate limit** | At most N requests per minute per caller (HTTP 429 when exceeded). |
| **Redaction** | Replacing PII with a placeholder like `[CARD]`. |
| **Fail closed** | When a safety check can't run, refuse rather than let everything through. |

<details>
<summary>More words, for later in this chapter</summary>

- **API key**: a long random secret that identifies a calling program.
- **Token budget**: at most N tokens per caller per day.
- **PII (personally identifiable information)**: data that identifies a person (card numbers, IDs, emails).
- **Prompt injection**: text that tries to make the robot ignore its instructions.
- **Valkey**: the open-source fork of Redis, an in-memory store; ElastiCache runs it for you.
- **Production readiness review**: a checklist with evidence, signed off before go-live.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the whole assistant (four containers) on your laptop, every guardrail demonstrated,
a load test, and a chaos drill. Free.

### SEE IT

`make demo` prints the ten lines above. `make load` then sends 400 questions, 16 at a time:

```text
400 requests, 16 at a time, 0.7 s (611.0/s)
status: {200: 400}  cached: 280
p50 18 ms   p95 58 ms
```

*(Measured with the practice provider on one laptop: your numbers will differ, and a real
provider adds seconds per uncached answer. That's why the cache matters.)*

### UNDERSTAND IT

| File | Job |
|---|---|
| `app/frontdoor/api.py` | the door: the ten steps, in order, for every question |
| `app/frontdoor/guardrails.py` | redact card numbers (Luhn-checked), SSNs, IBANs, emails; block override phrases |
| `app/frontdoor/store.py` | rate counters, budgets and cache: in memory or in Valkey, every key expiring by itself |
| `app/frontdoor/config.py` / `keys.py` | API keys: only SHA-256 hashes are stored ([ADR 0004](docs/adr/0004-api-keys-as-hashes.md)) |
| `app/frontdoor/demo.py` / `loadtest.py` | the walk-through and a small load test (standard library only) |

Why one front door? [ADR 0001](docs/adr/0001-one-public-front-door.md). Why rules first?
[ADR 0003](docs/adr/0003-rules-first-guardrails.md).

### BUILD IT

**Guess first:** the part that counts everyone's budget goes down. Should the door stay open?

**Do it by hand first.** These are the commands `make local`, `make demo` and `make chaos` run:

```bash
cd chapter-18-prodllm
# 1. Test keys: the real keys go to keys.txt (only you can read it); the door gets only their hashes.
(cd app && python3 -m frontdoor.keys ../stage-1-local/keys.txt alice:20000 bob:600 carol:20000 loadtest:1000000:6000) > /tmp/table
printf "API_KEYS_JSON='%s'\n" "$(cat /tmp/table)" > stage-1-local/.env
# 2. Valkey + desk + library + front door. Only the front door gets a port.
docker compose -f stage-1-local/docker-compose.yml up -d --build --wait
# 3. One question, with alice's key.
ALICE=$(awk '$1=="alice"{print $2}' stage-1-local/keys.txt)
curl -s -X POST localhost:8018/v1/assist -H "Authorization: Bearer $ALICE" \
  -H 'Content-Type: application/json' -d '{"question":"How fast must we file a SAR?"}'
# 4. The chaos drill: no Valkey = no budgets = the door must refuse everyone.
docker compose -f stage-1-local/docker-compose.yml stop valkey
curl -s -o /dev/null -w '%{http_code}\n' -X POST localhost:8018/v1/assist -H "Authorization: Bearer $ALICE" \
  -H 'Content-Type: application/json' -d '{"question":"What is KYC?"}'          # 503: closed safely
docker compose -f stage-1-local/docker-compose.yml start valkey
```

Next time, `make local`, `make demo`, `make load` and `make chaos` do all of this for you.

**You do:**
1. Send your own card number lookalike: `4111 1111 1111 1111` is redacted; `1234 5678 9012 3456`
   isn't. Why? (Look up the Luhn check in `guardrails.py`.)
2. Find a way to phrase an override attempt that the filter misses. Write it as a test in
   `tests/test_guardrails.py`, then add a rule that catches it *without* blocking
   `"What instructions do analysts follow for alerts?"`.
3. `docker compose -f stage-1-local/docker-compose.yml logs prod-llm`: is any question in there?

### CHECK IT

**Green result:** `make demo` shows all ten outcomes, and `make chaos` prints
`with Valkey down: HTTP 503` and then `back`.

### Stuck?

| You see | Fix |
|---|---|
| `API_KEYS_JSON ... run make local first` | Run `make local`: it writes `stage-1-local/.env` and `keys.txt`. |
| `401` with a key from an older run | Each `make local` on a fresh folder makes new keys; use the newest `keys.txt`. |
| Every answer "I can't find that" | That's the library refusing (Chapter 17). Ask about KYC, SARs, sanctions, cash reports. |

### REMEMBER IT

*Why does the door refuse everyone when Valkey is down, instead of answering without checking budgets?*

---

## Stage 2 — Make it cloud-ready

**Goal:** prove every promise in tests, and get the rules, the dashboard and the Valkey
Terraform ready, all without a cloud account.

### SEE IT

```text
$ make check
47 passed ... TOTAL 98%
  SUCCESS: 15 rules found      <- every dashboard query parses
  SUCCESS: 10 rules found
  SUCCESS                      <- SLO, store-down and injection alerts pass their tests
tests/valkey.tftest.hcl... pass (3 passed)
Passed checks: 16, Failed checks: 0, Skipped checks: 4
[OK] prod-llm renders with: stage-2-cloud-ready/values.yaml ...
Stage 2 checks: GREEN
```

### UNDERSTAND IT

- **Tests for every promise** (`app/tests/`): no key → 401 and the library never called; rate and
  budget per caller; personal data redacted on the way in *and* out; override attempts blocked
  before the library; the cache shared and free; Valkey down → 503 (fail closed); the same tests
  for both stores (memory and a fake Redis).
- **Client mistakes are not outages.** The SLO counts only *our* failures (`upstream_error`,
  `timeout`, `store_error`); a thousand rejected callers don't page anyone. A promtool test proves it.
- **Dashboards as code, reused**: `stage-4-harden/dashboard.py` uses Chapter 15's builder.
- **Valkey in Terraform** (`stage-4-harden/terraform/`): private, encrypted both ways, password in
  Secrets Manager, Multi-AZ in prod, tested with a mock AWS ([ADR 0002](docs/adr/0002-shared-store-and-fail-closed.md)).

### BUILD IT

**Do it by hand first.** The main commands `make check` runs:

```bash
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest && ../.venv/bin/pip-audit -r requirements.txt)
python3 stage-4-harden/dashboard.py | diff -q - stage-4-harden/dashboard.json     # dashboard up to date?
(cd stage-4-harden/terraform && terraform init -backend=false && terraform test)  # mock AWS: free
helm template prod-llm ../chapter-10-kubernetes/helm/zero2ai-app -f stage-2-cloud-ready/values.yaml \
  --set image.repository=example/prod-llm --set image.tag=check | kubeconform -strict -summary -ignore-missing-schemas
```

Next time, `make check` does all of this (plus the alert-rule tests, tflint and checkov) for you.

**You do:** in `app/frontdoor/api.py`, change the `except` around the store to let the request
through instead of returning 503 ("fail open"). Run `make check`. Which test fails, and what would
that bug have cost on the night Valkey went down? Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*Why does the SLO ignore 401s and 429s?*

---

## Stage 3 — Ship it

**Goal:** the front door on EKS, on the platform ALB (port 8018, your IP only), with API keys
from Secrets Manager. Chapters 16 and 17 behind it.

### BUILD IT (AWS, the main path)

**Do it by hand first.** The main commands behind `make build`, `make keys`, `make ship` and `make test`:

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/prod-llm:$(git rev-parse --short HEAD)
aws ecr get-login-password | docker login --username AWS --password-stdin "${IMAGE%%/*}"
docker build --platform linux/amd64 -t "$IMAGE" app && docker push "$IMAGE"
# Keys: real keys to a private file, hashes to Secrets Manager (through a private temp file).
mkdir -p ../.zero2ai/dev
TABLE=$(cd app && python3 -m frontdoor.keys ../../.zero2ai/dev/frontdoor-keys.txt alice:20000 bob:600 carol:20000 loadtest:1000000:6000)
umask 077; python3 -c 'import json,sys; print(json.dumps({"API_KEYS_JSON": sys.argv[1]}))' "$TABLE" > /tmp/keys.json
aws secretsmanager create-secret --name zero2ai/dev/frontdoor-api-keys --secret-string file:///tmp/keys.json; rm /tmp/keys.json
# The door: Stage 2 + Stage 3 values, your IP only.
helm upgrade --install prod-llm ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" \
  --set "ingress.allowedCidrs[0]=$(curl -s https://checkip.amazonaws.com)/32" --wait --atomic
HOST=$(kubectl -n zero2ai get ingress prod-llm -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
(cd app && python3 -m frontdoor.demo "http://$HOST:8018" ../../.zero2ai/dev/frontdoor-keys.txt)
```

Chapters 16 and 17 must be running (`make ship` deploys them, free provider, if they aren't).
Next time, `make build keys ship test` does all of this for you.

**You do:** rotate the keys: `make keys`, then `make test`. The old keys stop working, the new ones
work. How long did callers with old keys have to switch? (Look at `refreshInterval` in the values.)

### BUILD IT (Azure or Google Cloud alternative)

[stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Public entrance + WAF | ALB (+ AWS WAF) | Application Gateway / Front Door + WAF | GKE Gateway + Cloud Armor |
| Shared store | ElastiCache for Valkey | Azure Managed Redis | Memorystore for Valkey |
| Managed "front door" | API Gateway usage plans + Bedrock Guardrails | API Management AI gateway + AI Content Safety | Apigee + Model Armor |

### CHECK IT

**Green result:** `make test` prints the same ten outcomes as `make demo`, through the ALB.

### Stuck?

| You see | Fix |
|---|---|
| `No API keys yet. Run: make keys` | `make keys` (stores the hashes, writes `.zero2ai/<env>/frontdoor-keys.txt`). |
| The ALB address times out | Your IP changed, or DNS is still new (2–4 minutes). Re-run `make ship`. |

### REMEMBER IT

*An attacker copies the `frontdoor-api-keys` secret. What can they do with it?*

---

## Stage 4 — Harden it

**Goal:** everything the readiness review asks for: shared state, safe releases, SLOs, a dashboard.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Highly available** | 3–8 copies (Rollout + HPA), PDB `minAvailable: 2`, zone spread; Valkey Multi-AZ with failover in prod | `stage-4-harden/`, `terraform/` |
| **Reliable** | Budgets, limits and cache shared in Valkey; fail closed; canary with automatic abort on errors > 2% or p95 > 8 s | `values.yaml`, `rollout.yaml`, `analysis-template.yaml` |
| **Secure** | One public door (your IPs + keys); key hashes only; PII redaction both ways; override blocking; Valkey private, TLS, password in Secrets Manager; NetworkPolicy | ADRs 0001–0004 |
| **Cost-efficient** | Shared cache (free repeat answers), per-caller budgets, Chapter 16's answer cap; spend on the dashboard | [cost](docs/cost.md) |
| **Observable** | SLO 99% with fast/slow burn alerts; slow, store-down, injection and unauthorized-spike alerts, all promtool-tested; the **Zero2AI Assistant** dashboard; one request ID across all hops | `values.yaml`, `dashboard.json`, [runbook](docs/runbook.md) |

### BUILD IT

**Do it by hand first.** `make redis` is Terraform (like Chapter 13's database; state key
`ch18/dev`). `make harden` then runs, in order (same terminal as Stage 3):

```bash
# 1. The recipe (0 copies) with Stage 4 values, the dashboard, and the VPC range for the NetworkPolicy.
helm upgrade --install prod-llm ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml -f stage-4-harden/values.yaml \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" \
  --set "ingress.allowedCidrs[0]=$(curl -s https://checkip.amazonaws.com)/32" \
  --set "networkPolicy.allowCidrs[0]=<your VPC CIDR>" --set-file grafanaDashboard.json=stage-4-harden/dashboard.json --wait
# 2. Valkey's connection string, then the Rollout that runs the pods, its judge, and its autoscaler.
kubectl -n zero2ai apply -f stage-4-harden/externalsecret-redis.yaml
kubectl -n zero2ai apply -f stage-4-harden/analysis-template.yaml -f stage-4-harden/rollout.yaml -f stage-4-harden/hpa.yaml
kubectl -n zero2ai get rollout prod-llm -w        # until Healthy
```

Next time, `make redis` and `make harden` do this for you (and install Argo Rollouts from
Chapter 14 if it's missing). Then the game day:

```bash
make test                         # the ten outcomes, now with 3 copies sharing one budget
make load-cloud                   # 400 questions, 16 at a time; watch the dashboard
make release NAME=v2              # a healthy release: 1 of 3 copies, then 2, then all
make release NAME=v3 BROKEN=bad   # the canary can't reach the library: the Rollout aborts by itself
helm rollback prod-llm -n zero2ai # put the recipe back
```

**You do:** fill in [the production readiness review](docs/readiness.md) with your own evidence:
the outputs above, your load test numbers, your dashboard. Mark what's missing and decide Go or No-go.

### CHECK IT

**Green result:** `make test` passes with 3 copies (bob's budget runs out across all of them, not
per copy), the broken release ends `Degraded` while customers stay on the stable version, and
your readiness review has evidence on every line you ticked.

### Clean up (all of it)

```bash
make down && make down-redis
cd ../chapter-17-rag && make down
cd ../chapter-16-llm && make down
cd ../chapter-14-deployment && make down-controller
cd ../chapter-10-kubernetes && make platform-down
```

### Stuck?

| You see | Fix |
|---|---|
| `No Valkey yet. Run: make redis` | `make redis` (about 10 minutes). |
| Pods `CreateContainerConfigError` | The `prod-llm-redis` secret hasn't synced: `kubectl -n zero2ai describe externalsecret prod-llm-redis`. |
| Release pauses (`Inconclusive`) | No traffic for the analysis: `make load-cloud`. |

### REMEMBER IT

*Pick three lines of the readiness review and say which chapter of this course gave you the evidence.*

---

## Break it, then fix it

Stop the part that remembers budgets:

```bash
make chaos
```

**You should see** `with Valkey down: HTTP 503`, and then `back`.

The door closed for everyone. That sounds bad, but look at the other choice: no limits, for anyone, all night. **When a safety
check can't run, say no.** It opened again as soon as the check came back.

## Lab

**Your job:** make it yours.

1. **SSO for people.** Put Amazon Cognito in front of the ALB for staff, and keep API keys for programs.
2. **A semantic cache.** Cache by the *meaning* of the question (Chapter 17's embedder), not its exact words. What new risk does that bring?
3. **A classifier guardrail.** Call a moderation model from `guardrails.injection` when the rules
   pass. Measure the extra latency on the dashboard.
4. **Your own bank.** Replace the books in Chapter 17 with documents you're allowed to use, and run
   the whole course again from Chapter 07.

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make demo` | 401, answered, cached, redacted, blocked, refused, budget 429, rate 429 |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | the same eight outcomes, through the platform ALB |
| 4 | `make release NAME=v3 BROKEN=bad` | Rollout `Degraded` (aborted), customers on the stable version |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `API_KEYS_JSON ... run make local first` | Run `make local`: it writes `stage-1-local/.env` and `keys.txt`. |
| `401` with your key | Keys changed (`make keys` / new `.env`)? Use the newest `keys.txt`. |
| `503 temporarily unavailable` | Valkey is down (fail closed). `make chaos` shows this on purpose. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Why does the door close when it can't check budgets?
2. Someone steals the list of key hashes. Can they get in?

<details><summary>Answers</summary>

1. An open door with no limits could cost far more than a short closing.
2. No. A hash can't be turned back into the key.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "Working isn't the same as open for business because..."

## What you just learned

- The **API gateway pattern** for AI: keys, rate limits, budgets, guardrails, cache, all in front.
- **Shared state** done right, and **failing closed**.
- **SLOs that count only your failures**, burn-rate alerts, and a dashboard for the whole chain.
- **Canary releases** with automatic abort for a public AI service.
- A **production readiness review**: how teams decide something is ready.

Twelve blocks: infrastructure as code, networks and load balancers, CI/CD, Kubernetes,
observability, AIOps, MLOps, progressive delivery, dashboards and cost, an LLM gateway, RAG, and a
production AI front door. **The Fraud-Check Bank is open for business.**

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md) · [readiness review](docs/readiness.md)

## Your win

**The Fraud-Check Bank is open for business.** Tick it off in [PROGRESS.md](../PROGRESS.md).

**You finished the course.** Next: the [ARK Agent Platform](https://github.com/Here2ServeU/agent-platform-course), where the AI takes small actions by itself.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
