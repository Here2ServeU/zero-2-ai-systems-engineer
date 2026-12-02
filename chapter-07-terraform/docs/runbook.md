# Chapter 07 Runbook

One section per alarm, plus the problems learners hit most. Each alarm's description links here.

## The API never answers after `make ship`

1. Wait: the first boot builds the image, 3–5 minutes* on `t3.micro`.
2. Open a shell (no SSH needed): copy the `shell_command` output, e.g.
   `aws ssm start-session --target i-0abc... --region us-east-1`.
3. Read the startup log: `sudo tail -n 50 /var/log/zero2ai-bootstrap.log`.
4. Is the container running? `sudo docker ps` and `sudo docker logs fraud-api --tail 50`.
5. Still stuck: check your IP didn't change (`curl https://checkip.amazonaws.com`). Run
   `make ship` again: it updates the firewall rule to your new IP.

## system-check-failed
**Alarm:** `zero2ai-ch07-<env>-system-check-recover`. AWS hardware under the server failed.
- **Automatic action:** EC2 *recover* moves the server to new hardware. Same ID, IP, and disk.
- **You:** wait 5–10 minutes*, then run `make smoke`. If the alarm stays red for 30 minutes,
  replace the server: `terraform apply -replace=module.app_server.aws_instance.this ...`
  (use the same flags `make ship` printed).

## instance-check-failed
**Alarm:** `zero2ai-ch07-<env>-instance-check-reboot`. The operating system stopped answering
(out of memory, kernel panic, full disk).
- **Automatic action:** reboot. The container comes back because it runs with `--restart always`.
- **You:** open an SSM shell and look for the cause: `free -m`, `df -h`,
  `sudo journalctl -p err -b -1`. Out of memory on `t3.micro`? Use `t3.small`.

## cpu-high
**Alarm:** `zero2ai-ch07-<env>-cpu-high`. CPU above 80% for 15 minutes.
- **No automatic action** in this chapter. One server can't scale.
- **You:** is it real traffic or a stuck process? `top` in an SSM shell. For real traffic, a bigger
  `instance_type` is the quick fix; Chapter 08's Auto Scaling group is the real fix.

## Budget alert email
1. Open **Billing → Bills** and find the service that costs money.
2. `make down CLOUD=aws ENV=dev` and `ENV=prod`.
3. Check **EC2 → Instances** in every region you used.
