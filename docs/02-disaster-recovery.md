# Part 2 — Disaster Recovery Architecture

FinCorp's requirement: if the primary region is lost, the critical database must
be restorable in a **different region within 30 minutes**.

- **Primary region:** eu-west-1 — the live RDS PostgreSQL database.
- **DR region:** eu-central-1 — where backups are copied and the DB is restored.

This document explains the design. The step-by-step recovery procedure is in the
**[runbook](03-dr-runbook.md)**.

---

## The strategy: backup-and-restore (not hot standby)

There are several DR patterns (from cheapest/slowest to priciest/fastest):

| Pattern | Cost | Recovery speed |
|---------|------|----------------|
| **Backup & Restore** ← *we use this* | Low | Minutes |
| Pilot Light | Medium | Faster |
| Warm Standby | Higher | Very fast |
| Multi-region Active/Active | Highest | ~Instant |

The lab's 30-minute target is comfortably met by **backup-and-restore** using AWS
Backup with cross-region copy, and it's the most cost-effective. No standby
database runs in the DR region until we actually need it.

---

## Components (all in [terraform/](../terraform/))

### 1. The primary database — `modules/database/`
A PostgreSQL `db.t3.micro` in eu-west-1, **encrypted with a customer-managed KMS
key**, and tagged `Backup = daily`. That tag is the hook AWS Backup uses to find
it.

### 2. KMS keys, one per region — `modules/kms/` (instantiated twice)
This is the detail most people miss:

> **AWS Backup cannot copy a snapshot encrypted with a *default* AWS-managed key
> to another region.** Cross-region copy requires **customer-managed** keys.

So we create one CMK in eu-west-1 (encrypts the live DB + primary vault) and one
CMK in eu-central-1 (encrypts the copied backups + the restored DB). The copy
operation re-encrypts the recovery point with the DR region's key. Both key
policies grant the AWS Backup IAM role permission to use them.

### 3. AWS Backup — `modules/backup/` (+ role in `modules/backup-iam/`)
The heart of the DR plan:

```
Backup plan "fincorp-daily-cross-region"
└── rule "daily-with-dr-copy"
    ├── schedule: cron(0 5 * * ? *)        # daily 05:00 UTC
    ├── target vault: fincorp-primary-vault (eu-west-1)
    ├── lifecycle: delete after 7 days
    └── copy_action ───────────────────────▶ fincorp-dr-vault (eu-central-1)
                                              lifecycle: delete after 7 days
Selection: any resource tagged Backup=daily   (matches the RDS instance)
```

Each day, AWS Backup snapshots the RDS instance into the primary vault and the
`copy_action` automatically replicates that recovery point into the DR vault in
eu-central-1. That copied recovery point is what survives a primary-region loss.

### 4. Pre-built DR landing zone — `modules/network/` (instantiated for DR)
The DR region already has a VPC, two subnets, a DB subnet group, and a security
group waiting. Building this ahead of time means the restore has somewhere to land
immediately — no network setup eats into the 30-minute window.

---

## What "restore" actually does

`start-restore-job` takes a recovery point in the DR vault and provisions a brand
new RDS instance from it, in eu-central-1, into the pre-built subnet group. We
override three region-specific things in the recovery metadata:

- a new instance identifier (`...-dr-restored`),
- the DR **DB subnet group**,
- the DR **security group**,

and we drop the original Availability Zone (it doesn't exist in eu-central-1 — the
subnet group picks a valid one).

---

## RPO and RTO

- **RPO (Recovery Point Objective)** — how much data you can lose. With a daily
  schedule, RPO is up to 24 hours. Tighten it by increasing backup frequency
  (e.g. a continuous-backup / point-in-time rule) if the business needs less.
- **RTO (Recovery Time Objective)** — how long recovery takes. Target is 30
  minutes; `dr-restore.sh` measures and prints the actual elapsed time. For a
  small lab DB the restore typically completes in well under that.

> **Demo note:** the scheduled plan runs once a day. For a live walkthrough you
> don't wait for 05:00 UTC — `dr-backup-now.sh` performs the same backup + copy
> on demand so you have a fresh recovery point in eu-central-1 immediately.
