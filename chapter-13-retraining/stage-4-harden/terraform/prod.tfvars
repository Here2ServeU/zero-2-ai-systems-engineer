# Production: a standby in a second zone, longer backups, and no accidental deletes.
environment         = "prod"
multi_az            = true
backup_days         = 14
deletion_protection = true
final_snapshot      = true
