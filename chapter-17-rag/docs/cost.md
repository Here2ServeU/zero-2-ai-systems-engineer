# Chapter 17: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | Library + gateway containers; `PROVIDER=fake` is free | $0 (or tokens with a real provider) |
| 2 Cloud-ready | Tests and the library exam | $0 |
| 3 Ship | One small pod (plus Chapter 16's gateway) | ~$0 on top of the platform + tokens |
| 4 Harden | 2–4 pods | ~$0 while they fit on existing nodes + tokens |

\* Practice estimates; token prices depend on your provider and model.

**Where RAG spends money:** every answered question sends three passages (~300 input tokens in
this course) plus the question to the robot. Refused questions cost nothing (ADR 0003). Fewer,
better passages (`RAG_TOP_K`) are the main cost control.

**Make it cost $0:** `make down` here and in Chapter 16; `make local-down`.
