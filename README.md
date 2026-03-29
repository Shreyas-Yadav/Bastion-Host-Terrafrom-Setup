# Assignment #8 - Packer & Terraform

Custom AWS AMI built with Packer, provisioned with Terraform using modules.

## Architecture

- **VPC**: 10.0.0.0/16 with public (10.0.1.0/24) and private (10.0.2.0/24) subnets
- **Bastion host**: Amazon Linux 2 in public subnet, SSH allowed only from your IP
- **6 private EC2 instances**: Custom AMI (Amazon Linux 2 + Docker) in private subnet
- **NAT Gateway**: Allows private instances to reach the internet (outbound only)

```
Internet
    │
    ▼
Internet Gateway
    │
    ▼
Public Subnet (10.0.1.0/24)
  ├── Bastion Host (public IP)
  └── NAT Gateway (Elastic IP)
         │
         ▼
Private Subnet (10.0.2.0/24)
  └── 6 EC2 Instances (Packer AMI with Docker)
```

## Prerequisites

```bash
brew install packer terraform
```

## AWS Builder Account Credentials

Builder/lab accounts use **temporary credentials** (access key + secret + session token). Export them as environment variables before running any Packer or Terraform command — both tools pick them up automatically.

```bash
export AWS_ACCESS_KEY_ID="your-access-key-id"
export AWS_SECRET_ACCESS_KEY="your-secret-access-key"
export AWS_SESSION_TOKEN="your-session-token"
export AWS_DEFAULT_REGION="us-west-2"
```

> **Tip:** Your builder console usually has a button like "Copy credentials" or "AWS CLI credentials" that gives you these three lines pre-filled. Paste them directly into your terminal.
>
> **Session tokens expire** (typically every 1-4 hours). If you get `InvalidClientTokenId` or `ExpiredTokenException` errors, just re-export fresh credentials from the builder console and re-run the command.

Verify it works:
```bash
aws sts get-caller-identity
```

## Step 1: Generate SSH Key

```bash
mkdir -p ssh_keys
ssh-keygen -t ed25519 -f ssh_keys/assignment8 -N "" -C "assignment8@devops"
```

## Step 2: Build AMI with Packer

```bash
cd packer
packer init amazon-linux-docker.pkr.hcl
packer validate amazon-linux-docker.pkr.hcl
packer build amazon-linux-docker.pkr.hcl   # uses AWS_* env vars set above
cd ..
```

This takes ~5-8 minutes. Packer will print the AMI ID when done.

### Packer-built AMI in AWS Console

The resulting AMI (`amazon-linux-docker-*`) is visible in EC2 → AMIs. It contains Amazon Linux 2 with Docker installed and your SSH public key baked in.

![Packer AMI](screenshots/1-packer-ami.png)

## Step 3: Deploy Infrastructure with Terraform

```bash
cd terraform
terraform init
terraform plan
terraform apply
```


### Terraform Outputs

After `terraform apply` completes, outputs show the bastion's public IP, all 6 private instance IPs, VPC ID, and the Packer AMI ID that was auto-discovered.

![Terraform Output](screenshots/2-terraform-output.png)

## Step 4: Verify EC2 Instances

All 7 instances are visible in the AWS Console. The terminated instance is the temporary one Packer used to build the AMI — it is automatically cleaned up after the snapshot is taken.

![EC2 Instances](screenshots/3-ec2-instances.png)

- **Terminated**: Packer's temporary build instance (automatically cleaned up)
- **Running with public IP**: Bastion host in public subnet
- **6 Running (no public IP)**: Private instances in private subnet using the Packer AMI

## Step 5: Bastion Security Group

The bastion's security group allows SSH (port 22) **only from your IP address**. No other source can reach it.

![Bastion Security Group](screenshots/4-bastion-security-group.png)

## Connecting to Private Instances

Private instances are not directly reachable from the internet. Use SSH agent forwarding through the bastion.

### How to connect

```bash
# Add key to SSH agent
ssh-add ssh_keys/assignment8

# SSH to bastion with agent forwarding (-A flag)
ssh -A -i ssh_keys/assignment8 ec2-user@<BASTION_PUBLIC_IP>

# From inside the bastion, SSH to any private instance
ssh ec2-user@<PRIVATE_INSTANCE_IP>
```

The `-A` flag forwards your SSH agent to the bastion, so when you SSH from the bastion to a private instance, it uses your local private key without needing to copy it to the bastion.

### SSH to bastion → private instance → Docker verified

The screenshot below shows the full connection chain:
1. SSH into the bastion host from the local machine
2. SSH from the bastion into a private instance (`10.0.2.x`)
3. `docker --version` confirms Docker 25.0.14 is installed and working

![SSH and Docker Verification](screenshots/5-ssh-docker-verify.png)

## Cleanup

```bash
cd terraform
terraform destroy
```
