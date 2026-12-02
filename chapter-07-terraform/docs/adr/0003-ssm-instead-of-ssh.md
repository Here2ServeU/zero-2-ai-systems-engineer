# ADR 0003: Reach servers through Systems Manager, not SSH

**Status:** Accepted · **Chapter:** 07

## Context
Beginners need a shell on the server to read logs. The traditional way is SSH: open port 22,
create a key pair, keep the private key safe.

## Options
- **A. SSH with a key pair.** Familiar. Port 22 is scanned by bots within minutes of going online;
  private keys get lost, shared, or committed by mistake.
- **B. AWS Systems Manager Session Manager.** No open port, no key. Access is controlled by IAM
  and every session is logged in CloudTrail.

## Decision
B. The server gets an instance role with only `AmazonSSMManagedInstanceCore`. The only open
port is 80, and only from the learner's IP.

## Consequences
- Learners install the Session Manager plugin for the AWS CLI.
- Azure (Bastion or `az ssh vm` with Entra ID) and Google Cloud (IAP + OS Login) have the same
  pattern; the alternatives open no SSH port either.
