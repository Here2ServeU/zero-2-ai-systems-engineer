# Chapter 09: What it costs

`*` = list prices when this chapter was built; estimates only.

| Item | Cost* |
|---|---|
| GitHub Actions on a **public** repo | Free |
| GitHub Actions on a **private** repo | 2,000 free minutes/month on the Free plan; one CI run uses about 8–12 minutes* |
| IAM OIDC provider and roles | Free |
| ECR storage | $0.10 per GB-month; each image is ~250 MB*, and the lifecycle policy keeps 20 → ~$0.50/month* at most |
| ECR basic scan on push | Free |
| CodeQL | Free for public repos; private repos need GitHub Advanced Security |
| Azure Container Registry Basic | ~$5/month* |
| Google Artifact Registry | 0.5 GB free, then $0.10 per GB-month |

## Make it cost $0
`make down` (deletes the ECR repository and its images), then delete the GitHub variables.
