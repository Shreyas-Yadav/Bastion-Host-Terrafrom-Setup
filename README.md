# Assignment #11 - Multi-OS EC2 Configuration with Ansible

Multi-OS AWS infrastructure provisioned with Terraform (using `terraform-aws-modules`) and configured with Ansible.

## Architecture

- **VPC**: 10.0.0.0/16 with public (10.0.1.0/24) and private (10.0.2.0/24) subnets
- **Ansible Controller**: Amazon Linux 2 in public subnet, SSH allowed only from your IP. Ansible is installed automatically via `user_data`.
- **3 Ubuntu 22.04 instances**: Private subnet, tagged `OS: ubuntu`
- **3 Amazon Linux 2023 instances**: Private subnet, tagged `OS: amazon`
- **NAT Gateway**: Allows private instances to reach the internet (outbound only)

```
Internet
    │
    ▼
Internet Gateway
    │
    ▼
Public Subnet (10.0.1.0/24)
  ├── Ansible Controller (public IP, Amazon Linux 2)
  └── NAT Gateway (Elastic IP)
         │
         ▼
Private Subnet (10.0.2.0/24)
  ├── 3 Ubuntu 22.04 instances      (OS: ubuntu)
  └── 3 Amazon Linux 2023 instances (OS: amazon)
```

## Terraform Modules Used

All infrastructure uses community modules from `terraform-aws-modules`:

| Module | Source | Purpose |
|--------|--------|---------|
| VPC | `terraform-aws-modules/vpc/aws` | VPC, subnets, IGW, NAT Gateway, route tables |
| Security Groups | `terraform-aws-modules/security-group/aws` | Controller SG + private instances SG |
| EC2 Instances | `terraform-aws-modules/ec2-instance/aws` | Controller + Ubuntu × 3 + Amazon Linux × 3 |

## Prerequisites

```bash
brew install terraform ansible
```

## AWS Credentials

Builder/lab accounts use **temporary credentials**. Export before running any command:

```bash
export AWS_ACCESS_KEY_ID="your-access-key-id"
export AWS_SECRET_ACCESS_KEY="your-secret-access-key"
export AWS_SESSION_TOKEN="your-session-token"
export AWS_DEFAULT_REGION="us-east-1"
```

Verify:
```bash
aws sts get-caller-identity
```

## Step 1: Generate SSH Key

```bash
mkdir -p ssh_keys
ssh-keygen -t ed25519 -f ssh_keys/assignment8 -N "" -C "assignment8@devops"
```

## Step 2: Deploy Infrastructure with Terraform

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

After apply, note the outputs:

```bash
terraform output
```

Key outputs:
- `ansible_controller_public_ip` — SSH into this
- `ubuntu_instance_private_ips` — 3 private IPs
- `amazon_instance_private_ips` — 3 private IPs

## Step 3: Configure Ansible Inventory

Edit `ansible/inventory/hosts.ini` and replace the placeholder values with the IPs from `terraform output`:

```ini
[ubuntu]
ubuntu-1 ansible_host=<UBUNTU_IP_1> ansible_user=ubuntu
ubuntu-2 ansible_host=<UBUNTU_IP_2> ansible_user=ubuntu
ubuntu-3 ansible_host=<UBUNTU_IP_3> ansible_user=ubuntu

[amazon]
amazon-1 ansible_host=<AMAZON_IP_1> ansible_user=ec2-user
amazon-2 ansible_host=<AMAZON_IP_2> ansible_user=ec2-user
amazon-3 ansible_host=<AMAZON_IP_3> ansible_user=ec2-user

[all:vars]
ansible_ssh_private_key_file=../ssh_keys/assignment8
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ForwardAgent=yes -o ProxyCommand="ssh -W %h:%p -A -i ../ssh_keys/assignment8 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null ec2-user@<CONTROLLER_PUBLIC_IP>"'
```

## Step 4: Run Ansible Playbook

```bash
# Add key to SSH agent (required for ProxyCommand through the controller)
ssh-add ssh_keys/assignment8

cd ansible

# Verify all 6 hosts are reachable
ansible all -m ping -i inventory/hosts.ini

# Run the full playbook
ansible-playbook playbooks/site.yml -i inventory/hosts.ini
```

### What the playbook does

**Ubuntu instances** (`apt`):
1. Update apt cache and upgrade all packages
2. Install Docker (`docker.io`)
3. Add `ubuntu` user to the `docker` group
4. Ensure Docker service is started and enabled
5. Report Docker version and disk usage

**Amazon Linux 2023 instances** (`dnf`):
1. Update all packages
2. Install Docker
3. Add `ec2-user` to the `docker` group
4. Ensure Docker service is started and enabled
5. Report Docker version and disk usage

## Connecting Manually

Private instances are not directly reachable from the internet. Use the controller as a jump host:

```bash
ssh-add ssh_keys/assignment8

# SSH to controller
ssh -A ec2-user@<CONTROLLER_PUBLIC_IP>

# From controller to a private Ubuntu instance
ssh ubuntu@<UBUNTU_PRIVATE_IP>

# From controller to a private Amazon Linux instance
ssh ec2-user@<AMAZON_PRIVATE_IP>
```

## Cleanup

```bash
cd terraform
terraform destroy
```
