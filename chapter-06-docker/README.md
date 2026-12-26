# Chapter 06: Pack Your Program into a Box (Docker)

8 small steps · Runs free on your laptop · Easier with a helper the first time · Matches Chapter 06 in the book

> **Core idea:** Pack the code and its helpers together. It runs the same anywhere.

**Before you start:** open your terminal, and go to the course folder, `zero-2-ai-systems-engineer`.
**Remember this?** What should an API do with a bad request? *(Refuse it, and say what's wrong.)*
Type every command exactly as written.

## The story

In Chapter 05 you built a front desk (an API) and ran it on *your* laptop. But here's a worry
every builder has: "It works on my computer... will it work on someone else's?" Maybe their
computer has a different Python, or a missing helper, and it breaks.

The fix is to pack your program into a **lunchbox** — your code *and* every helper it needs,
all sealed together — so it runs the exact same way on any computer. The tool that makes these
lunchboxes is called **Docker**. A sealed lunchbox is called a **container**, and the recipe
for making one is a **Dockerfile**.

> **Good news:** the program *inside* the box is the **same** fraud front desk you already
> built in Chapter 05. We're not writing new app code — we're just learning to pack it up.

**Your station:** pack it. It's station 6 of 6 on the way to the bank.

```text
set up -> first try -> judge fairly -> keep notes -> front desk -> [PACK IT]
```

**Three steps today:**

1. **Build** the box: `docker build`
2. **Run** it: `docker run`
3. **Knock** on its door, then clean up

## Your path

| Step | What you do |
|:-:|---|
| 1 | Install Docker Desktop (this is the fiddly part) |
| 2 | Go to the chapter's code folder |
| 3 | Build the lunchbox (the image) |
| 4 | Run the lunchbox (start a container) |
| 5 | Check it's running |
| 6 | Knock on its door |
| 7 | Stop and clean up |
| 8 | The one-button way (Docker Compose) |

## What you will build

A self-contained lunchbox (a Docker **image**) holding your fraud API, then you'll run it as a
**container** and knock on its door — just like Chapter 05, but now fully packed up. Expected
result: `curl http://localhost:5000/health` answers `healthy` from inside the box.

---

## New words

| Word | Plain words |
|---|---|
| **Image** | The recipe/snapshot Docker builds (the *packed* lunchbox, before it's opened). |
| **Container** | A *running* copy of an image (the lunchbox, opened and in use). |
| **Dockerfile** | The recipe that tells Docker how to build the image. |

<details>
<summary>More words, for later in this chapter</summary>

- **Docker** — the tool that packs your program into a lunchbox so it runs the same everywhere.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Let's do it, one small step at a time

### Step 1 — Install Docker Desktop (this is the fiddly part)

Before anything else, you need Docker itself.

1. Go to **docker.com/products/docker-desktop** and download **Docker Desktop** for your
   system (Windows or Mac).
2. Install it like a normal app, then **open it**. Wait until its little whale icon shows it's
   "running" (it can take a minute the first time).
3. **Check it worked** — open your terminal and type:

   ```bash
   docker --version
   ```

   **What you should see:** something like `Docker version 24.0.6`.

> This install is the trickiest part of the whole book — it touches deep computer
> settings and sometimes asks for a restart. If a more experienced person is around, this is a
> great moment to have them sit with you. Once Docker is installed, the rest is easy.

### Step 2 — Go to the chapter's code folder

```bash
cd chapter-06-docker
```

Inside you'll find the same `app/` from Chapter 05, plus two new files:

- **`Dockerfile`** — the recipe for the lunchbox.
- **`docker-compose.yml`** — a one-button way to start the whole thing.

**What the `Dockerfile` recipe says, in plain words (you don't edit it — just understand it):**

- Start from a small box that already has Python inside.
- Copy in the shopping list (`requirements.txt`) and install all the helpers.
- Copy in our actual program files (`app/`).
- Switch to a plain, non-boss user for safety.
- Open window (**port**) `5000` and, when the box turns on, start the program with
  `python api.py`.

### Step 3 — Build the lunchbox (the image)

```bash
docker build -t zero2ai-fraud-api:v1.0 .
```

- `docker build` — "follow the recipe and bake an **image**."
- `-t zero2ai-fraud-api:v1.0` — give the image a name (`zero2ai-fraud-api`) and a version tag
  (`v1.0`), like a label on the lunchbox.
- the `.` at the end — "the recipe is in *this* folder."

**What you should see:** lots of steps scrolling by (downloading Python, installing helpers),
ending with something like `naming to ... zero2ai-fraud-api:v1.0` and no errors. The first build
is slow; later builds are much faster because Docker remembers the parts that didn't change.

### Step 4 — Run the lunchbox (start a container)

```bash
docker run -d -p 5000:5000 --name fraud-api zero2ai-fraud-api:v1.0
```

- `docker run` — "open the lunchbox and start it" (this running copy is a **container**).
- `-d` — run it quietly in the background (so your terminal stays free).
- `-p 5000:5000` — connect window 5000 on *your* computer to window 5000 *inside* the box, so
  you can reach it.
- `--name fraud-api` — give this running container a friendly name.

**What you should see:** a long string of letters and numbers (the container's ID). That means
it started.

### Step 5 — Check it's running

```bash
docker ps
```

- `docker ps` lists the lunchboxes that are currently open and running.

**What you should see:** one line showing `fraud-api`, the image name, and `0.0.0.0:5000->5000`.

### Step 6 — Knock on its door

**Guess first:** the program is in a box now. Will the answer look different from Chapter 05?

```bash
curl http://localhost:5000/health
```

**What you should see:** the same friendly answer as Chapter 05:

```
{"status":"healthy","ts":"2026-06-16T12:00:00"}
```

Your fraud front desk is now answering from *inside the lunchbox*. The very same program
would now run identically on any computer that has Docker.

You can also peek at the logbook inside the box:

```bash
docker logs fraud-api
```

### Step 7 — Stop and clean up

When you're done:

```bash
docker stop fraud-api && docker rm fraud-api
```

- `docker stop` closes the running container.
- `docker rm` removes it (the *image* recipe stays, so you can run it again anytime).

### Step 8 — The one-button way (Docker Compose)

Typing all those flags gets old. There's a file, `docker-compose.yml`, that remembers them for
you. From the `chapter-06-docker` folder:

```bash
docker compose up -d      # build + start everything in the background
docker compose down       # stop and clean up
```

**What you should see:** `compose up` builds and starts the container in one go; `curl
http://localhost:5000/health` works exactly the same. `compose down` tidies it all away.

---

## Break it, then fix it

Start the box without opening its window. Leave out `-p 5000:5000`:

```bash
docker rm -f fraud-api
docker run -d --name fraud-api zero2ai-fraud-api:v1.0
curl http://localhost:5000/health
```

**You should see** `Failed to connect`, or `Connection refused`. But `docker ps` says the box is running!

The program is fine. Nobody can reach it, because no window is open. Fix it:

```bash
docker rm -f fraud-api
docker run -d -p 5000:5000 --name fraud-api zero2ai-fraud-api:v1.0
```

Wait a few seconds, and knock again. **Running doesn't mean reachable.** Then clean up: `docker rm -f fraud-api`

## Lab

**Your job:** use the box a few ways.

- **Change the version tag.** Build again with `docker build -t zero2ai-fraud-api:v1.1 .`,
  then run `docker ps` (after starting it) and notice the new `v1.1` label.
- **Talk to the boxed model.** With the container running, send a `/predict` request exactly
  like Chapter 05's Step 6. The boxed front desk answers FRAUD or LEGIT just the same.
- **List your lunchboxes.** Run `docker images` to see every image you've built, with names
  and tags.
- **Read the health check.** Start it with `docker compose up -d`. Wait a minute, and run `docker ps`. The `STATUS` column says
  `healthy`: Docker knocks on `/health` every 30 seconds for you.

## Checkpoint

Run `docker compose up -d`, wait a few seconds, then `curl http://localhost:5000/health`.

**You should see** `"status":"healthy"`. Then `docker compose down`.

## Stuck?

| You see | What it means, and what to do |
|---|---|
| `docker: command not found` or "Cannot connect to the Docker daemon" | Docker isn't installed, or **Docker Desktop isn't open and running**. Open Docker Desktop and wait for the whale icon to say it's running, then try again (Step 1). |
| "port is already allocated" / "address already in use" | Window 5000 is busy. Stop any old container (`docker stop fraud-api`) or the Chapter 05 server (Ctrl+C in its terminal), then run Step 4 again. |
| `permission denied` while building or running (common on Linux) | Make sure Docker Desktop is running. On Linux you may need to run the command with `sudo`, or ask a helper to add your user to the `docker` group. |
| "name fraud-api is already in use" | A container with that name already exists. Remove it with `docker rm -f fraud-api`, then run Step 4 again. |
| The build is very slow the first time | That's normal. It's downloading Python and the helpers once. Later builds reuse them and are quick. |

## Self-check

1. What's the difference between an image and a container?
2. What does `-p 5000:5000` do?

<details><summary>Answers</summary>

1. The image is the packed box. The container is a running copy.
2. It joins window 5000 on your computer to window 5000 in the box.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "I pack it in a box so that..."

## What you just learned

- **Docker** packs your program *and its helpers* into a sealed **container** so it runs the
  same on any computer.
- A **Dockerfile** is the recipe; building it creates an **image**; running the image creates a
  **container**.
- Key commands: `docker build`, `docker run`, `docker ps`, `docker logs`, `docker stop`,
  `docker rm`.
- **Docker Compose** (`docker compose up -d` / `down`) starts and stops everything with one
  short command.
- The program inside the box is the **same** fraud API you built in Chapter 05 — only now it's
  portable.

## Your win

**Your model runs the same on any computer with Docker.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 07: The Blueprint Office (Terraform)](../chapter-07-terraform/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
