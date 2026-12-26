# Chapter template

## The page, for every chapter (01–18)

The order is the same as in Python for AI/ML Systems:

1. Title, one line of facts, and the **core idea** in one sentence
2. **Before you start**, and **Remember this?** with one question from the chapter before
3. **The story**, **Your station**, and **Three steps today**
4. **Your path**, and what you'll build
5. **New words**: three in the table. The others go under "for later"
6. The steps (01–06) or the four stages (07–18), with a **Guess first** before a run
7. **Break it, then fix it**: one safe break, what you'll see, and how to undo it
8. **Lab**, **Checkpoint**, **Stuck?**, **Self-check**, **Teach it back**, **Your win**

Keep the `### Step N` and `## Stage N` headings as they are. Other pages link to them. Run every command before you write
down what it prints.

## Chapters 07–18

Every chapter from 07 on uses the same layout and the same four stages, so you always know
where you are and what comes next.

## Folder layout

```text
chapter-NN-name/
  README.md               The lesson. Opens with the finished result, then the four stages.
  Makefile                One command per stage (see below).
  stage-1-local/          Runs free on your laptop.
  stage-2-cloud-ready/    Same thing, made portable: config from env vars, modules, tests.
  stage-3-ship/
    aws/                  Primary path, complete.
    azure/                Alternative.
    gcp/                  Alternative.
  stage-4-harden/         Reliable, secure, cost-efficient, highly available.
  tests/                  Automated checks (no cloud account needed).
  docs/
    build-along.md        One-page sheet: block, steps, checkpoint, stuck cards, recall question.
    adr/                  Architecture Decision Records: one file per important choice and why.
    runbook.md            What to do when an alert fires or something breaks in the cloud.
    cost.md               What it costs, and how to make it cost nothing.
```

## Make commands (the same in every chapter)

| Command | What it does | Cost |
|---|---|---|
| `make help` | Lists the commands | Free |
| `make tools` | Checks the tools this chapter needs | Free |
| `make local` | Stage 1: build and run on your laptop | Free |
| `make local-down` | Stops Stage 1 | Free |
| `make check` | Stage 2: format, validate, lint, test, scan | Free |
| `make ship CLOUD=aws` | Stage 3: build in the cloud (`aws`, `azure` or `gcp`) | Costs money |
| `make harden CLOUD=aws` | Stage 4: apply the production settings | Costs money |
| `make down CLOUD=aws` | Deletes everything Stages 3–4 created | Stops the cost |

> **Windows:** use WSL (Windows Subsystem for Linux) so `make` works. If you can't, every
> `make` command in a README is followed by the plain commands it runs.

## The lesson shape (inside each stage)

1. **SEE IT**: the finished result first.
2. **UNDERSTAND IT**: everyday picture, then a diagram, then the real term.
3. **BUILD IT**: I do, we do, you do. It starts with **Do it by hand first**: the real commands
   the stage's `make` targets run, in order, one line each on what they do, then "Next time,
   `make <target>` does all of this for you." Type them once; then let `make` do it.
4. **CHECK IT**: one command, and the exact green result you should see.
5. **REMEMBER IT**: one recall question and the block's place on the [course map](../COURSE_MAP.md).

Every stage has a **Stuck?** box with the two most common errors and their fixes.

## House rules

- No secrets in code, ever. Config comes from environment variables or the cloud's secret store.
- Every cloud resource is tagged `Project`, `Chapter`, `Environment`, `ManagedBy`.
- Every Stage 3 and 4 ends with `make down`.
- Every number about time or cost that you have not measured yourself is marked `*`.
- Generic names only (`zero2ai-...`). Never an employer's or client's name.
