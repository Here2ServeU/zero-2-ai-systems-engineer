# ADR 0004: People use short-lived credentials; no access keys on laptops

**Status:** Accepted · **Chapter:** 07

## Context
Terraform on a laptop needs AWS credentials. The old course created an IAM user with a long-lived
access key saved in `~/.aws/credentials`. Leaked keys are the most common cause of stolen AWS
accounts and surprise bills.

## Options
- **A. IAM user + long-lived access key.** Simple; dangerous if leaked; never expires.
- **B. IAM Identity Center (SSO).** What companies use. On the AWS **Free plan**, turning it on
  converts the account to the Paid plan and ends the free credits.
- **C. IAM user with console password + MFA, and `aws login`** (AWS CLI 2.32+). The CLI gets
  credentials that expire in 15 minutes and refresh for up to 12 hours. Nothing secret is stored
  long-term.

## Decision
C. One IAM user, `zero2ai-admin`, with `AdministratorAccess` and MFA, used through `aws login`.
Terraform reads the same login through a `credential_process` profile (`zero2ai-tf`).

Why administrator? Later chapters create IAM roles, clusters, and registries. Scoping a policy
for all of that is a lesson of its own and would block beginners on permission errors. The
machines get least privilege instead: the server's role allows only SSM (ADR 0003), and the CI
robot in Chapter 09 gets narrow roles through OIDC.

## What a company does instead
IAM Identity Center with permission sets per job (read-only, developer, admin-break-glass),
sessions of a few hours, and admin access granted only for a time-boxed approved task.

## Consequences
- Learners need AWS CLI 2.32 or newer.
- Credentials expire after 12 hours; learners run `aws login` again.
