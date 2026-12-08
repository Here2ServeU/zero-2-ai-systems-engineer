# ADR 0005: Chapter 10 runs Chapter 09's cloud-ready image

**Status:** Accepted · **Chapter:** 10

## Decision
Every stage runs `chapter-10-kubernetes/app`, this chapter's own copy of Chapter 09's app, so
Chapter 10 never reaches into another chapter's folder (gunicorn on 8000, user 10001, `/health` + `/ready`, JSON
logs). Stage 4 runs the exact image Chapter 09's release workflow signed (`SIGNED_IMAGE`).

## Why
The bank is one system: the teller built and inspected in Chapter 09 is the one that moves into
the apartment building. It also removes the old "swap Flask for gunicorn in production" step:
the image is production-grade from the start.

## Consequences
- `podSecurityContext.runAsUser` is 10001 to match the image.
- The old Chapter 06 copy that used to live in `chapter-10-kubernetes/fraud-api/` is gone: every
  chapter from 10 on now runs Chapter 09's image.
