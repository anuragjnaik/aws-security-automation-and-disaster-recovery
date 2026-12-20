# Task 6 – AWS Security Automation, Compliance & Disaster Recovery

## 1. Architecture (one paragraph for the mentor)
Terraform builds a VPC and one EC2 server (no SSH, IMDSv2, encrypted disk, managed through SSM).
CloudTrail records every API call and AWS Config records resource configuration; both write to a
private, encrypted, versioned S3 logs bucket. Config rules check compliance. GuardDuty detects threats
and Security Hub gathers findings. EventBridge rules send HIGH/CRITICAL findings and NON_COMPLIANT
Config results to an SNS topic (email). A Lambda function scans for misconfigurations (open SSH, public
S3, users without MFA, unencrypted disks) on a schedule and whenever a security group changes.
AWS Backup takes daily backups of everything tagged Backup=true and keeps them for N days.

```
 Terraform ──► VPC + EC2 (Backup=true)
                │ API calls                      ┌────────────► AWS Backup vault (daily, 7-day retention)
                ▼                                │
 CloudTrail ─► S3 logs bucket ◄─ AWS Config ─► Config rules
                │                                      │ NON_COMPLIANT
 GuardDuty ─┐   │                                      ▼
 SecurityHub┴──►  EventBridge rules ───────────────► SNS ──► your email
 SG change / schedule ─► Lambda checker ───────────────┘
```

## 2. Requirement → file map
| # | Requirement                 | File(s)                                  |
|---|-----------------------------|------------------------------------------|
| 1 | Terraform infrastructure    | providers.tf, variables.tf, network.tf   |
| 2 | IAM best practices          | iam.tf                                   |
| 3 | CloudTrail + Config         | cloudtrail_config.tf                     |
| 4 | GuardDuty + Security Hub    | securityhub_guardduty.tf                 |
| 5 | S3 security                 | s3.tf                                    |
| 6 | AWS Backup                  | backup.tf                                |
| 7 | Lambda + SNS + EventBridge  | lambda.tf, notifications.tf, lambda/     |
| 8 | DR restore test            | Section 4 below                          |
| 9 | Documentation               | this README                              |

## 3. Security findings (fill in from YOUR Security Hub / Config / Lambda after apply)
| Source | Finding | Severity | Action taken |
|--------|---------|----------|--------------|
|        |         |          |              |

## 4. Disaster Recovery procedure (tested)
Scenario: the EC2 server is deleted/corrupted.
1. Take an on-demand backup (or use the scheduled one):
   `aws backup start-backup-job --backup-vault-name <vault> --resource-arn <instance_arn> --iam-role-arn <backup_role_arn>`
   (values come from `terraform output`)
2. Wait until job status = COMPLETED (Console → AWS Backup → Jobs).
3. Simulate disaster: terminate the EC2 instance (Console or `aws ec2 terminate-instances`).
4. Console → AWS Backup → Backup vaults → <vault> → select the recovery point → Restore.
   Choose the same VPC/subnet and security group, IAM role = Default role, then Restore.
5. Check Restore jobs = Completed; new instance running; connect through Session Manager.
6. Record: backup time, disaster time, restore finished time → RTO = restore finished – disaster time.
   RPO = disaster time – last backup time.
Note: Terraform state still points to the old instance. After the test run `terraform apply -refresh-only`
or just `terraform destroy` at the end.

## 5. Clean up
`terraform destroy`  (then check Security Hub / GuardDuty / Config are gone in the console to avoid charges).
