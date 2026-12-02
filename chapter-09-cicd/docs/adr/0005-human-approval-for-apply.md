# ADR 0005: The robot plans on every PR; a human approves every apply

**Status:** Accepted · **Chapter:** 09

## Decision
`ch09-infra.yml` runs `terraform plan` on pull requests that touch Chapter 08 and writes the summary
to the run page. `apply` only runs when started by hand, from `main`, through the `aws-dev`
environment, which requires your approval (`stage-4-harden/protect-main.sh` sets this up).

## Why
Infrastructure changes can delete things. Seeing the plan before merging, and approving the apply,
is how teams avoid "the pipeline deleted production".

## Consequences
- Slower than fully automatic apply; that's the point for infrastructure.
- Application releases (images) stay fully automatic, because they are signed, scanned, immutable,
  and easy to roll back.
