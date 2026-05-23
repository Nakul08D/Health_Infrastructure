# QA Environment: ALB Subnet Configuration Fix

## Issue Summary

All QA applications were misconfigured with **private subnets** for their Application Load Balancers (ALBs), even though the ALBs were configured as `internet-facing`. This prevented external access to the applications.

**Discovery Date:** During claims-web QA deployment  
**Root Cause:** ALBs placed in private subnets (with NAT Gateway routing) instead of public subnets (with Internet Gateway routing)

## Technical Background

### Why This Matters

An **internet-facing ALB** requires public subnets because:
- It needs direct connectivity to/from the Internet Gateway (IGW)
- Private subnets only route outbound traffic through NAT Gateways
- Inbound traffic from the internet cannot reach resources in private subnets through NAT

### Network Architecture

**VPC:** `vpc-09cd8663c2b84b41f` (QA VPC in us-west-1)

#### Private Subnets (for ECS Tasks) ✅
- `subnet-0178715868c6eb836` - us-west-1b (192.168.4.0/24) - Routes via NAT Gateway
- `subnet-02f989d1852fb8d6e` - us-west-1a (192.168.3.0/24) - Routes via NAT Gateway

**Purpose:** ECS tasks run here for security (no direct internet access)

#### Public Subnets (for ALBs) ✅
- `subnet-0d4f0431f35096e15` - us-west-1a (192.168.1.0/24) - Routes via Internet Gateway
- `subnet-083dea3ee5ba5d539` - us-west-1b (192.168.2.0/24) - Routes via Internet Gateway

**Purpose:** ALBs must be here to accept traffic from the internet

#### Additional Public Subnets (Available)
- `subnet-014e8cfe6da4cd3c1` - us-west-1a (192.168.5.0/24) - Routes via Internet Gateway
- `subnet-0be56b7f13bbaca14` - us-west-1b (192.168.6.0/24) - Routes via Internet Gateway

## Affected Applications

All QA applications had the same misconfiguration:

| Application | Status | Fix Applied |
|------------|--------|-------------|
| **claims-web** | ❌ Misconfigured | ✅ Fixed (tfvars + example) |
| **coreapi** | ❌ Misconfigured | ✅ Fixed (example only) |
| **data-pipelines-python** | ❌ Misconfigured | ✅ Fixed (example only) |
| **enroll-web** | ❌ Misconfigured | ✅ Fixed (example only) |
| **directory-web** | ❌ Misconfigured (worse - used same var for ALB + ECS) | ✅ Fixed (refactored) |
| **keycloak** | ❌ Misconfigured (dynamic selection could pick private) | ✅ Fixed (refactored) |

## Changes Made

### 1. Standard Applications (claims-web, coreapi, data-pipelines-python, enroll-web)

**Before:**
```hcl
alb_subnet_ids = [
  "subnet-0178715868c6eb836",  # PRIVATE subnet
  "subnet-02f989d1852fb8d6e"   # PRIVATE subnet
]
```

**After:**
```hcl
# Load Balancer Subnets (PUBLIC subnets required for internet-facing ALB)
alb_subnet_ids = [
  "subnet-0d4f0431f35096e15",  # us-west-1a public subnet (192.168.1.0/24)
  "subnet-083dea3ee5ba5d539"   # us-west-1b public subnet (192.168.2.0/24)
]
```

**Files Updated:**
- `claims-web/claims-web.tfvars` (actual config)
- `claims-web/claims-web.tfvars.example`
- `coreapi/coreapi.tfvars.example`
- `data-pipelines-python/data-pipelines-python.tfvars.example`
- `enroll-web/enroll-web.tfvars.example`

### 2. Directory-Web (Required Refactoring)

**Problem:** Used a single `subnet_ids` variable for both ALB and ECS tasks.

**Changes:**
1. Added new `alb_subnet_ids` variable in `variables.tf`
2. Updated `main.tf` to use `alb_subnet_ids` for ALB
3. Kept `subnet_ids` for ECS tasks (private subnets)
4. Updated `directory-web.tfvars.example` with both variables

**Files Modified:**
- `directory-web/variables.tf` (added `alb_subnet_ids` variable)
- `directory-web/main.tf` (changed ALB to use `alb_subnet_ids`)
- `directory-web/directory-web.tfvars.example` (split subnet configuration)

### 3. Keycloak (Required Refactoring)

**Problem:** Dynamically selected subnets using availability zones, which could pick private subnets.

**Changes:**
1. Removed dynamic subnet selection logic (`data.aws_subnets.by_az` and `local.alb_subnets`)
2. Added explicit `alb_subnet_ids` variable in `variables.tf`
3. Updated ALB resource to use `alb_subnet_ids`
4. Updated `keycloak.tfvars.example` with explicit public subnets

**Files Modified:**
- `keycloak/variables.tf` (added `alb_subnet_ids` variable)
- `keycloak/main.tf` (replaced dynamic selection with explicit variable)
- `keycloak/keycloak.tfvars.example` (added `alb_subnet_ids` configuration)

## Deployment Instructions

### For New Deployments

All `.tfvars.example` files have been fixed. Simply:

1. Copy the example file:
   ```bash
   cp <app-name>.tfvars.example <app-name>.tfvars
   ```

2. Update any sensitive values (passwords, etc.)

3. Deploy as normal:
   ```bash
   terraform init
   terraform plan -var-file=<app-name>.tfvars
   terraform apply -var-file=<app-name>.tfvars
   ```

### For Existing Deployments (e.g., claims-web)

If you already have a deployment with the wrong subnets:

1. Update the `alb_subnet_ids` in your `.tfvars` file to use public subnets
2. Apply the changes:
   ```bash
   terraform plan -var-file=<app-name>.tfvars
   terraform apply -var-file=<app-name>.tfvars
   ```
3. Terraform will **recreate the ALB** in the new subnets
4. DNS will need a few minutes to propagate
5. The ECS service will automatically re-register targets with the new ALB

### For directory-web and keycloak

These require the infrastructure code changes (already committed):

1. Pull the latest infrastructure code
2. Update your `.tfvars` file with the new `alb_subnet_ids` variable
3. Run `terraform init` (may need to refresh state)
4. Apply as normal

## Verification

After applying the fix, verify the ALB is accessible:

```bash
# Get the ALB DNS name
aws elbv2 describe-load-balancers --region us-west-1 \
  --names <app-name>-qa \
  --query 'LoadBalancers[0].DNSName' \
  --output text

# Test connectivity
curl -I http://<alb-dns-name>/
```

You should receive an HTTP response instead of a timeout.

## Prevention

### For New Applications

When creating new applications in QA (or any environment):

1. **Always use separate variables** for ALB and ECS subnets
2. **ALB subnets** must be public (route to Internet Gateway)
3. **ECS subnets** should be private (route to NAT Gateway) for security
4. Verify subnet routing before deployment:
   ```bash
   aws ec2 describe-route-tables --region us-west-1 \
     --filters "Name=association.subnet-id,Values=<subnet-id>" \
     --query 'RouteTables[0].Routes[*].[DestinationCidrBlock,GatewayId,NatGatewayId]'
   ```

### Checklist for New App Deployments

- [ ] ALB configured with `alb_subnet_ids` variable
- [ ] `alb_subnet_ids` points to public subnets (with igw-* routes)
- [ ] ECS tasks configured with `subnet_ids` variable  
- [ ] `subnet_ids` points to private subnets (with nat-* routes)
- [ ] Security groups allow ALB → ECS communication on correct port
- [ ] Target group health checks configured correctly

## References

- AWS VPC: `vpc-09cd8663c2b84b41f`
- Internet Gateway: `igw-08fccf28b5f18a1b9`
- NAT Gateway: `nat-052b658a9ccaa1437`
- Public Subnets: `subnet-0d4f0431f35096e15`, `subnet-083dea3ee5ba5d539`
- Private Subnets: `subnet-0178715868c6eb836`, `subnet-02f989d1852fb8d6e`

## Related Issues

This fix also uncovered and resolved a port mismatch in claims-web:
- Application was listening on port 3000
- Infrastructure was configured for port 80
- Fixed by updating `container_port = 3000` in tfvars

---

**Last Updated:** Jan 9, 2026 (during initial claims-web QA deployment)  
**Author:** Infrastructure Team  
**Status:** ✅ All example files fixed, claims-web deployed successfully
