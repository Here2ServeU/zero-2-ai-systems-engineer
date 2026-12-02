# ADR 0001: GitHub Actions is the robot inspector

**Status:** Accepted · **Chapter:** 09

## Context
Every change must be linted, tested, scanned, and built the same way, every time, without anyone
remembering to do it.

## Options
- **A. Jenkins / self-hosted runner.** Full control; a server to patch and secure.
- **B. The cloud's own CI** (CodePipeline, Azure Pipelines, Cloud Build). Tied to one cloud.
- **C. GitHub Actions.** Lives next to the code, free minutes for public repos, OIDC to all three
  clouds, huge library of actions.

## Decision
C, with one rule that makes it trustworthy: **`make check` locally runs the same steps as CI**
(`stage-1-local/check.sh` mirrors `ch09-ci.yml`), so a green laptop predicts a green robot.

## Consequences
- Third-party actions are code we run with our permissions: pinned by SHA (ADR 0003).
- Self-hosted runners are out of scope; a company with private networks would add them.
