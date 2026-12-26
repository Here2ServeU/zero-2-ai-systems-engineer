# Chapter 16: The Translator's Desk (LLM Gateway)

4 stages · the first two are free, on your laptop

> **Core idea:** One desk holds the key, and counts every word.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** What should every panel do? *(Answer a question.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 16** in the book. Block **10 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.16.0`. Runs on the [Chapter 10](../chapter-10-kubernetes) platform; its numbers feed the [Chapter 15](../chapter-15-dashboards) control room.

> ### Money and keys: read this first
>
> A large language model (LLM) from Anthropic, OpenAI or Google is a paid online service. You
> reach it with an **API key**: think of it as a **credit card for a robot**.
>
> - **You don't need a key for this chapter.** Everything runs free with the practice provider
>   (`PROVIDER=fake`), which answers from the text it's given. Add a key only when you want real answers.
> - **You need only one provider.** Pick the one you have an account with.
> - **Never put a key in a file, in code, or in git.** Keep it in an environment variable in your
>   terminal (`export ANTHROPIC_API_KEY=...`); in the cloud it lives in AWS Secrets Manager.
> - **Get permission first** if the account isn't yours.

## The story

A smart writing robot is brilliant, slow, sometimes busy, and **costs money every time you ask**.
If every app in the bank called it directly, the bank would have keys in ten places, ten
different ideas about timeouts, and no idea what it spends.

So the bank sets up a **translator's desk** (an **LLM gateway**):

1. **One key, one drawer.** Only the desk has the key, read from the secret store.
2. **One set of rules.** Maximum question size, maximum answer length, a deadline, and polite
   retries when the robot says "busy" (and never when it says "your key is wrong").
3. **One meter.** Tokens in, tokens out, estimated dollars, by provider and model.
4. **Any robot.** Anthropic, OpenAI or Google (or the free practice one) behind the same door.
5. **Privacy.** The desk never writes customers' words into its logs.

```text
 Chapter 17 library ─┐                          ┌─▶ Anthropic  (ANTHROPIC_API_KEY)
 Chapter 18 front   ─┼─▶ llm-api  POST /v1/chat ─┼─▶ OpenAI     (OPENAI_API_KEY)
 door (later)        │   limits · retries ·      ├─▶ Google     (GEMINI_API_KEY)
                     │   tokens · cost · metrics └─▶ practice   (free, no key)
        inside the cluster only (no public entrance)
```

**Your station:** talk to the writing robot safely. It's block 10 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Open** one desk for every app
2. **Set** the limits
3. **Count** the words and the cost

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** (the practice provider). A real provider costs a little per question |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

Every AI feature in the bank asks **one desk**, not the robot companies directly. The desk holds
the key, enforces the limits, retries when the robot is busy, counts every word and its price,
and never writes down what customers typed.

```text
$ make ask
{
    "cost_usd": 0.000124,
    "model": "fake-echo-1",
    "provider": "fake",
    "request_id": "de92ac788355",
    "text": "This is the practice provider (LLM_PROVIDER=fake). Set a real provider to get real answers.",
    "usage": { "input_tokens": 14, "output_tokens": 22 }
}
$ make metrics
llm_requests_total{model="fake-echo-1",outcome="ok",provider="fake"} 1.0
```

```text
THE FRAUD-CHECK BANK                     blocks built: 10 of 12
  [07] ... [15] ......................... built
  [16 Translator's desk]  <-- you are here (lit)
  [17 Library] .......................... next
```

---

## New words

| Word | Plain words |
|---|---|
| **API key** | The secret that lets you call (and pay for) a provider. |
| **Token** | A piece of a word (~4 characters). Providers charge per token, in and out. |
| **LLM gateway** | One service that every app uses to reach LLMs. |

<details>
<summary>More words, for later in this chapter</summary>

- **LLM (large language model)**: the smart writing robot.
- **Provider adapter**: the small piece of code that speaks one provider's API.
- **Retry with backoff**: try again after 1 s, 2 s, 4 s … but only for "busy", never for "wrong key".
- **Rate limit (HTTP 429)**: the provider asking you to slow down.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the gateway on your laptop, free, then (optionally) with a real provider.

### SEE IT

`make local` then `make ask` prints the JSON above. With a key, `make local PROVIDER=anthropic`
and `make ask Q="What is KYC, in one sentence?"` give a real answer with real token counts.

### UNDERSTAND IT

| File | Job |
|---|---|
| `app/gateway/config.py` | settings from environment variables; a default model per provider |
| `app/gateway/providers.py` | one adapter per provider (plain HTTPS), plus the free practice one |
| `app/gateway/client.py` | the rules: request checks, retries with backoff + jitter, cost |
| `app/gateway/api.py` | the door: `/v1/chat`, `/health`, `/ready`, `/metrics`; JSON logs without prompts |

Why plain HTTPS instead of three SDKs? [ADR 0002](docs/adr/0002-plain-https-not-sdks.md).

### BUILD IT

**Guess first:** the practice robot is free. Will the desk still show a cost?

**Do it by hand first.** These are the commands `make local`, `make ask` and `make metrics` run:

```bash
cd chapter-16-llm
LLM_PROVIDER=fake docker compose -f stage-1-local/docker-compose.yml up -d --build --wait
curl -s localhost:8016/ready                              # {"provider":"fake","status":"ready"}
curl -s -X POST localhost:8016/v1/chat -H 'Content-Type: application/json' \
  -d '{"question":"In one sentence: what does KYC mean at a bank?","max_tokens":120}'
curl -s localhost:8016/metrics | grep '^llm_'             # calls, tokens, estimated cost
```

With a real provider (the key is read from your terminal by Docker Compose, never from a file):

```bash
export ANTHROPIC_API_KEY=...                              # or OPENAI_API_KEY / GEMINI_API_KEY
LLM_PROVIDER=anthropic docker compose -f stage-1-local/docker-compose.yml up -d --wait
```

Next time, `make local [PROVIDER=anthropic]`, `make ask Q="..."` and `make metrics` do this for you.

**You do:**
1. Ask for a 2,000-token answer: `curl ... -d '{"question":"hi","max_tokens":2000}'`. What does
   the desk say, and why does that protect the bank's money?
2. With a real provider, run `make ask` three times and `make metrics`. How much did it cost?
3. `docker compose -f stage-1-local/docker-compose.yml logs llm-api`. Is your question in there?

### CHECK IT

**Green result:** `make ask` returns `text`, `usage` and `cost_usd`, and `make metrics` shows
`llm_requests_total{...outcome="ok"...}`.

### Stuck?

| You see | Fix |
|---|---|
| `Set ANTHROPIC_API_KEY in this terminal first` | `export ANTHROPIC_API_KEY=...` in the same terminal. |
| `anthropic answered HTTP 401` | Wrong or revoked key. |
| `anthropic answered HTTP 404` | The model was retired. Set a current one: `LLM_MODEL=... make local PROVIDER=anthropic`. |

### REMEMBER IT

*Why does the desk retry a "429" but not a "401"?*

---

## Stage 2 — Make it cloud-ready

**Goal:** prove every adapter works without calling anyone, and package the gateway for the cluster.

### SEE IT

```text
$ make check
29 passed ... TOTAL 98%
No known vulnerabilities found
  SUCCESS: 4 rules found
  SUCCESS                         <- the four LLM alerts pass their tests
[OK] llm-api renders with: stage-2-cloud-ready/values.yaml ...
[OK] the key comes from Secrets Manager; none in the chart
Stage 2 checks: GREEN
```

### UNDERSTAND IT

- **A fake internet.** `tests/test_providers.py` plays each provider with `httpx.MockTransport`
  and checks the exact request (URL, headers, body) and how the answer is read. 401 isn't
  retried; 429 and 5xx are; error bodies (which can echo the prompt) are never kept.
- **Bad requests never cost money.** `tests/test_api.py` checks that every rejected request
  (too long, wrong roles, `max_tokens` above the cap) never reaches the provider.
- **No prompts in logs**, checked by a test that sends a card number ([ADR 0003](docs/adr/0003-no-prompts-in-logs.md)).
- **No Ingress.** `make check` fails if the gateway ever gets a public entrance
  ([ADR 0001](docs/adr/0001-one-gateway-holds-the-keys.md)).

### BUILD IT

**Do it by hand first.** The main commands `make check` runs:

```bash
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest && ../.venv/bin/pip-audit -r requirements.txt)
helm template llm-api ../chapter-10-kubernetes/helm/zero2ai-app -f stage-2-cloud-ready/values.yaml \
  --set image.repository=example/llm-api --set image.tag=check | kubeconform -strict -summary -ignore-missing-schemas
```

Next time, `make check` does all of this (and the alert-rule tests) for you.

**You do:** in `app/gateway/providers.py`, make 401 retryable (add it to the list in
`_raise_for`). Run `make check`. Which test fails, and what would that bug cost at 3 a.m.? Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*How can you test an adapter for a paid API without a key and without spending anything?*

---

## Stage 3 — Ship it

**Goal:** the gateway on EKS, inside the cluster only, with its key from AWS Secrets Manager.

### BUILD IT (AWS, the main path)

The Chapter 10 platform must be up. Its Terraform already made the secret
`zero2ai/<env>/llm-api-keys` (empty) and gave External Secrets permission to read only
`zero2ai/<env>/*`.

**Do it by hand first.** These are the main commands behind `make build`, `make ship` and `make test`:

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/llm-api:$(git rev-parse --short HEAD)
aws ecr get-login-password | docker login --username AWS --password-stdin "${IMAGE%%/*}"
docker build --platform linux/amd64 -t "$IMAGE" app && docker push "$IMAGE"
# 1. Free first: the practice provider.
helm upgrade --install llm-api ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" --wait --atomic
kubectl -n zero2ai port-forward svc/llm-api 8016:80 &
curl -s -X POST localhost:8016/v1/chat -H 'Content-Type: application/json' -d '{"question":"hi"}'; kill %1
# 2. A real provider: the key goes into Secrets Manager (from your terminal, never a file) ...
export ANTHROPIC_API_KEY=...
bash ../chapter-10-kubernetes/scripts/put-llm-secret.sh dev
# ... and External Secrets copies it into the cluster for the gateway.
helm upgrade llm-api ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai --reuse-values \
  --set env.LLM_PROVIDER=anthropic --set externalSecret.enabled=true \
  --set externalSecret.remoteKey=zero2ai/dev/llm-api-keys --set 'externalSecret.keys[0]=ANTHROPIC_API_KEY' --wait --atomic
```

Next time, `make build`, `make ship [PROVIDER=anthropic]` and `make test` do this for you
(`make ship` first checks the key is in Secrets Manager, without printing it).

**You do:** `kubectl -n zero2ai get secret llm-api-secrets -o yaml`. The key is there (base64,
which is *not* encryption). Who can read it? (`kubectl auth can-i get secrets -n zero2ai --as ...`).
That's why Stage 4 keeps the namespace small and RBAC tight.

### BUILD IT (Azure or Google Cloud alternative)

[stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Key store | Secrets Manager + External Secrets | Key Vault + External Secrets | Secret Manager + External Secrets |
| Managed LLM (no key: cloud identity) | Amazon Bedrock | Azure AI Foundry / Azure OpenAI | Vertex AI |
| Private service | no Ingress + NetworkPolicy | same | same |

### CHECK IT

**Green result:** `make test` prints `helm test passed`, an answer, and the counters.

### Stuck?

| You see | Fix |
|---|---|
| `No ANTHROPIC_API_KEY in zero2ai/dev/llm-api-keys` | `export ANTHROPIC_API_KEY=...` then `bash ../chapter-10-kubernetes/scripts/put-llm-secret.sh dev`. |
| `helm ... failed: context deadline exceeded`, pod not Ready | `/ready` says no key: `kubectl -n zero2ai describe externalsecret llm-api`. |

### REMEMBER IT

*The library (Chapter 17) needs answers from the robot. Why should it never get the key itself?*

---

## Stage 4 — Harden it

**Goal:** a gateway the bank can depend on, with alarms for errors, slowness and spend.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Highly available** | 2–4 copies (HPA), PDB, spread across zones | `stage-4-harden/values.yaml` |
| **Secure** | No Ingress; NetworkPolicy: only `zero2ai` pods and Prometheus; key only in Secrets Manager; no prompts in logs; non-root, read-only disk, no gunicorn control socket | same + ADRs |
| **Reliable** | Deadline per call, 2 retries with backoff + jitter, honours `Retry-After`; `/ready` fails without a key so no traffic goes to a broken copy | `client.py`, values |
| **Cost-efficient** | `MAX_OUTPUT_TOKENS` cap; `llm_cost_usd_total` per provider and model; `LLMSpendHigh` alarm | values, [cost](docs/cost.md) |
| **Observable** | `LLMGatewayErrors`, `LLMGatewaySlow`, `LLMSpendHigh`, `LLMGatewayNotConfigured`, unit-tested with promtool, each with a [runbook](docs/runbook.md) entry | `stage-4-harden/` |

### BUILD IT

**Do it by hand first.** `make harden` is Stage 3's `helm upgrade` with one more file:
`-f stage-4-harden/values.yaml` (plus the same provider settings). Then look at what it added:

```bash
kubectl -n zero2ai get hpa,pdb,networkpolicy,prometheusrule -l app.kubernetes.io/instance=llm-api
```

Next time, `make harden` does this for you (with the provider you shipped).

**You do: test the fence.** From a pod in another namespace, try to call the gateway:

```bash
kubectl run outsider -n default --rm -it --image=curlimages/curl:8.11.1 --restart=Never -- \
  curl -s -m 5 http://llm-api.zero2ai/health || echo "blocked: good"
```

### CHECK IT

**Green result:** the HPA, PDB, NetworkPolicy and PrometheusRule exist, and the outsider is blocked.

### Clean up

```bash
make down
cd ../chapter-10-kubernetes && make platform-down
```

Revoke keys you no longer need in the provider's console.

### REMEMBER IT

*Your bill doubled overnight. Which alert should have told you, and which setting caps the damage
per answer?*

---

## Break it, then fix it

Ask for a very long answer:

```bash
curl -s -X POST localhost:8016/v1/chat -H 'Content-Type: application/json' -d '{"question":"hi","max_tokens":2000}'
```

**You should see** the desk refuse, with this message: `max_tokens must be 1-512`.

The robot was never called, so it cost nothing. Without a limit, one mistake in one app could run up the bill. Ask again with
`"max_tokens":120`.

## Lab

**Your job:** make it yours.

1. **Fallback.** If the main provider fails twice, try a second one. Where would that code go,
   and what new test proves it?
2. **Streaming.** Providers can send the answer word by word. What changes in the gateway's
   timeouts and metrics?
3. **Bedrock adapter.** Write `BedrockProvider` using the AWS SDK and Pod Identity (no key). What
   does the Terraform need?

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make ask` | JSON with `text`, `usage`, `cost_usd` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | `helm test passed` and an answer through the tunnel |
| 4 | `make harden` | an HPA, a PDB, a NetworkPolicy and a PrometheusRule for `llm-api` |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `Set ANTHROPIC_API_KEY in this terminal first` | `export ANTHROPIC_API_KEY=...` in the same terminal, then `make local PROVIDER=anthropic`. |
| `anthropic answered HTTP 401` | Wrong or revoked key. Make a new one in the provider's console. |
| `anthropic answered HTTP 404` | The model name was retired: set `LLM_MODEL` to a current one from the provider's list. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Why retry when the robot says "busy" (429), but not "wrong key" (401)?
2. How do you test a paid service for free?

<details><summary>Answers</summary>

1. Busy passes. A wrong key stays wrong.
2. With a fake one that answers in the same shape.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "Every app should use one desk because..."

## What you just learned

- An **LLM gateway**: one door, one key, one set of limits, one meter.
- **Provider adapters** over plain HTTPS, tested with a fake internet.
- **Retries with backoff** for the right errors only, and **deadlines**.
- Keys in a **secret store**, synced by External Secrets; **no prompts in logs**.
- **Token and cost accounting** with an alert on spend.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**Your AI has one door, one key and one bill.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 17: The Library (RAG)](../chapter-17-rag/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
