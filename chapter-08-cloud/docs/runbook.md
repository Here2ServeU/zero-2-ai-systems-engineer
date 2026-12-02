# Chapter 08 Runbook

## The front door never answers after `make ship`
1. Servers build the image on first boot: give it 10 minutes*.
2. **EC2 → Target groups → zero2ai-ch08-<env>-tg → Targets.** Are they *healthy*, *initial*, or
   *unhealthy*?
3. *Unhealthy*: open a shell on one: **EC2 → Instances →** pick a `zero2ai-ch08-...-app` →
   **Connect → Session Manager**, then `sudo tail -n 50 /var/log/zero2ai-bootstrap.log`.
4. No targets at all: **EC2 → Auto Scaling groups → Activity** tells you why launches failed.
5. `403`/timeout from your laptop only: your IP changed. Run `make ship` again.

## 5xx-errors
**Alarm:** `zero2ai-ch08-<env>-5xx-errors`. Visitors are getting server errors.
1. Which kind? **CloudWatch → Metrics → ApplicationELB**: `HTTPCode_Target_5XX_Count` = the app
   failed; `HTTPCode_ELB_5XX_Count` = the front door had no healthy server to send to.
2. ELB 5xx: go to *healthy-hosts-low* below.
3. Target 5xx: SSM into a server, `sudo docker logs fraud-api --tail 100`. Was there a recent
   release? Roll back by setting the previous `app_repo_ref` / `image_uri` and running `make harden`
   (the instance refresh replaces servers in batches).

## p95-latency
**Alarm:** `zero2ai-ch08-<env>-p95-latency`. The slowest 5% of requests take over 1 second.
1. Is CPU high? **EC2 → Auto Scaling groups → Monitoring.** The target-tracking policy should
   already be adding servers; check **Activity**.
2. At `max_size` already? Raise `max_size` in `prod.tfvars` and `make harden`.
3. CPU fine but slow: the app is waiting on something. Chapter 11 adds the tracing to find out what.

## healthy-hosts-low
**Alarm:** `zero2ai-ch08-<env>-healthy-hosts-low`. Fewer healthy servers than `min_size` for 5 minutes.
1. Usually self-healing is mid-way: the ASG is replacing a server. Check **Activity**.
2. Every new server fails? A bad release or a broken bootstrap. Read the bootstrap log on one
   (above) and roll back the version.
3. One whole AZ unhealthy? Check the [AWS Health Dashboard](https://health.aws.amazon.com/health/status).
   With `per_az` NAT the other AZs keep working; nothing to do but watch.

## Budget alert email
Open **Billing → Bills**. The usual surprise is NAT gateways. `make down` for both environments.
