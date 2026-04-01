# Assignment #9 - Packer, Terraform & Prometheus/Grafana Monitoring

Custom AWS AMI built with Packer, provisioned with Terraform using modules. Assignment 9 adds a monitoring stack (Prometheus + Grafana) deployed on a dedicated EC2 instance to collect and visualize metrics from all private instances.

## Architecture

- **VPC**: 10.0.0.0/16 with public (10.0.1.0/24) and private (10.0.2.0/24) subnets
- **Bastion host**: Amazon Linux 2 in public subnet, SSH allowed only from your IP
- **6 private EC2 instances**: Custom AMI (Amazon Linux 2 + Docker + node_exporter) in private subnet
- **Monitoring instance**: Custom AMI running Prometheus + Grafana as Docker containers in private subnet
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
  ├── 6 EC2 Instances (Packer AMI with Docker + node_exporter)
  └── Monitoring Instance (Prometheus :9090 + Grafana :3000)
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

The Packer AMI includes Amazon Linux 2 with Docker and **node_exporter** pre-installed. node_exporter is a Prometheus agent that exposes CPU, memory, disk, and network metrics on port 9100 — this is how Prometheus scrapes data from each private instance.

```bash
cd packer
packer init amazon-linux-docker.pkr.hcl
packer validate amazon-linux-docker.pkr.hcl
packer build amazon-linux-docker.pkr.hcl   # uses AWS_* env vars set above
cd ..
```

### Packer-built AMI in AWS Console

The resulting AMI (`amazon-linux-docker-*`) is visible in EC2 → AMIs. It contains Amazon Linux 2 with Docker installed, node_exporter configured as a systemd service, and your SSH public key baked in.

![Packer AMI](screenshots-a9/1-packer-build.png)

## Step 3: Deploy Infrastructure with Terraform

`monitoring.tf` is included in the Terraform config and automatically provisions the monitoring EC2 instance alongside the 6 private instances.

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### Terraform Outputs

After `terraform apply` completes, outputs include:
- `bastion_public_ip` — public IP of the bastion host
- `private_instance_private_ips` — list of all 6 private instance IPs
- `monitoring_instance_ip` — private IP of the Prometheus/Grafana instance
- `ssh_tunnel_command` — pre-built SSH command to forward Prometheus (9090) and Grafana (3000) ports locally
- `vpc_id`, `packer_ami_id`, `my_detected_ip`

![Terraform Output](screenshots-a9/2-terraform-output.png)

## Step 4: Verify EC2 Instances

All 8 instances are visible in the AWS Console:
- **1 terminated**: Packer's temporary build instance (automatically cleaned up)
- **1 running with public IP**: Bastion host in public subnet
- **6 running (no public IP)**: Private instances using the Packer AMI
- **1 running (no public IP)**: Monitoring instance (Prometheus + Grafana)

![EC2 Instances](screenshots-a9/3-ec2-instances.png)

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
3. `docker --version` confirms Docker is installed and working

![SSH and Docker Verification](screenshots/5-ssh-docker-verify.png)

---

## Assignment 9: Prometheus & Grafana Monitoring

### How It Works

The monitoring instance runs two Docker containers on a shared `monitoring` network:
- **Prometheus** (`prom/prometheus:latest`) on port 9090 — scrapes node_exporter metrics from all 6 private instances and itself every 15 seconds
- **Grafana** (`grafana/grafana:latest`) on port 3000 — pre-provisioned with a Prometheus datasource and a dashboard showing CPU and memory utilization per instance

The private instances expose metrics via **node_exporter** on port 9100 (systemd service). The monitoring security group grants the monitoring instance access to port 9100 on all private instances.

### Step 6: Open SSH Tunnel to Monitoring Instance

The monitoring instance has no public IP. Use the SSH tunnel command from Terraform outputs to forward ports locally:

```bash
# Copy the ssh_tunnel_command from terraform output, or run manually:
ssh -i ssh_keys/assignment8 \
    -L 9090:<MONITORING_IP>:9090 \
    -L 3000:<MONITORING_IP>:3000 \
    -N ec2-user@<BASTION_PUBLIC_IP>
```

The `-N` flag keeps the tunnel open without running a remote command. Leave this terminal running while you access the UIs.

### Step 7: Verify Prometheus Targets

With the tunnel open, navigate to:

```
http://localhost:9090/targets
```

You should see **7 targets all in state UP**:
- 6 private instances (`10.0.2.x:9100`)
- 1 monitoring instance (itself, via the `node` job)

![Prometheus Targets](screenshots-a9/4-prometheus-targets.png)

### Step 8: View Grafana Dashboard

Navigate to:

```
http://localhost:3000
```

Login with:
- **Username**: `admin`
- **Password**: `admin`

The "EC2 Instance Monitoring" dashboard is pre-provisioned and loads automatically. Go to **Dashboards → Browse → EC2 Instance Monitoring**.

#### CPU Utilization Panel

Shows real-time CPU usage (%) for each EC2 instance as a time series. Uses the query:
```
100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

![Grafana Dashboard](screenshots-a9/5-grafana-dashboard.png)

The dashboard shows both CPU and Memory Utilization % per instance as time series panels.

---

## Cleanup

```bash
cd terraform
terraform destroy
```
