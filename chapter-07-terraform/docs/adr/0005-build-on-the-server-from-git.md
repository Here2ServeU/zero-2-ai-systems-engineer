# ADR 0005: Chapter 07 builds the app on the server from a Git tag

**Status:** Accepted for Chapters 07–08 · Replaced in Chapter 09

## Context
The server needs the fraud API container. Normally you push an image to a registry (ECR) and the
server pulls it. The registry and the robot that pushes to it arrive in Chapter 09.

## Options
- **A. Registry now.** Correct, but adds ECR, image tags, and pull permissions to an already full
  chapter.
- **B. Clone the course repo at a pinned ref and run `docker build` on first boot.** Slower boot
  (3–5 minutes*), but needs nothing but the internet.

## Decision
B for Chapters 07 and 08, with `app_repo_ref` pinned to a tag in prod (Stage 4).

## Consequences
- Every server builds its own image: slow and slightly different each time if the ref moves.
- Chapter 09 replaces this with a signed image in ECR, and Chapter 08's servers can switch to it
  with one variable (`image_uri`).
