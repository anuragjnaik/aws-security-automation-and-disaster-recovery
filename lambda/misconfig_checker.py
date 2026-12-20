"""
Security misconfiguration checker (Task 6, item 7).

Checks:
  1. Security groups open to the whole internet on SSH (22) or RDP (3389)
  2. S3 buckets without full "Block Public Access" or without versioning
  3. IAM users with console password but NO MFA
  4. Unencrypted EBS volumes

If anything is found, it sends ONE email through SNS.
Triggered by EventBridge (schedule + security-group-change event).
"""
import os
import boto3
from botocore.exceptions import ClientError

ec2 = boto3.client("ec2")
s3 = boto3.client("s3")
iam = boto3.client("iam")
sns = boto3.client("sns")

TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]  # set by Terraform
RISKY_PORTS = [22, 3389]


def check_security_groups():
    findings = []
    paginator = ec2.get_paginator("describe_security_groups")
    for page in paginator.paginate():
        for sg in page["SecurityGroups"]:
            for rule in sg.get("IpPermissions", []):
                open_to_world = any(
                    r.get("CidrIp") == "0.0.0.0/0" for r in rule.get("IpRanges", [])
                ) or any(
                    r.get("CidrIpv6") == "::/0" for r in rule.get("Ipv6Ranges", [])
                )
                if not open_to_world:
                    continue

                all_traffic = rule.get("IpProtocol") == "-1"
                from_port = rule.get("FromPort")
                to_port = rule.get("ToPort")
                for port in RISKY_PORTS:
                    in_range = (
                        from_port is not None and from_port <= port <= to_port
                    )
                    if all_traffic or in_range:
                        findings.append(
                            f"[SG] {sg['GroupId']} ({sg['GroupName']}) allows port {port} from the internet"
                        )
    return findings


def check_s3_buckets():
    findings = []
    for bucket in s3.list_buckets()["Buckets"]:
        name = bucket["Name"]
        try:
            cfg = s3.get_public_access_block(Bucket=name)["PublicAccessBlockConfiguration"]
            if not all(cfg.values()):
                findings.append(f"[S3] {name}: Block Public Access is only partly enabled")
        except ClientError as err:
            code = err.response["Error"]["Code"]
            if code == "NoSuchPublicAccessBlockConfiguration":
                findings.append(f"[S3] {name}: Block Public Access is NOT configured")
            continue

        try:
            status = s3.get_bucket_versioning(Bucket=name).get("Status")
            if status != "Enabled":
                findings.append(f"[S3] {name}: versioning is not enabled")
        except ClientError:
            pass
    return findings


def check_iam_mfa():
    findings = []
    paginator = iam.get_paginator("list_users")
    for page in paginator.paginate():
        for user in page["Users"]:
            username = user["UserName"]
            try:
                iam.get_login_profile(UserName=username)  # has console password?
            except ClientError:
                continue  # no console access -> MFA not needed for console
            if not iam.list_mfa_devices(UserName=username)["MFADevices"]:
                findings.append(f"[IAM] user {username} has console access but no MFA")
    return findings


def check_ebs_encryption():
    findings = []
    paginator = ec2.get_paginator("describe_volumes")
    for page in paginator.paginate(Filters=[{"Name": "encrypted", "Values": ["false"]}]):
        for vol in page["Volumes"]:
            findings.append(f"[EBS] volume {vol['VolumeId']} is not encrypted")
    return findings


def lambda_handler(event, context):
    findings = []
    findings += check_security_groups()
    findings += check_s3_buckets()
    findings += check_iam_mfa()
    findings += check_ebs_encryption()

    if findings:
        message = "Security misconfigurations found:\n\n" + "\n".join(findings)
        sns.publish(
            TopicArn=TOPIC_ARN,
            Subject="Security misconfiguration alert",
            Message=message,
        )
        print(message)
    else:
        print("No misconfigurations found.")

    return {"findings_count": len(findings), "findings": findings}
