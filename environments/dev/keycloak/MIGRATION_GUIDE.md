# Keycloak Infrastructure Migration Guide

## Summary of Changes

Your Keycloak infrastructure has been modernized to follow AWS best practices and provide a sustainable, scalable deployment. This guide explains what changed and how to migrate.

## What Changed

### Previous Architecture

- ❌ Single EC2 instance (t3.medium)
- ❌ Embedded database
- ❌ No load balancing
- ❌ Manual scaling required
- ❌ No automated backups (at instance level)
- ❌ Limited monitoring

### New Architecture

- ✅ **ECS Fargate**: Serverless container deployment
- ✅ **RDS PostgreSQL**: Managed database with automated backups
- ✅ **Application Load Balancer**: Automatic traffic distribution
- ✅ **Auto Scaling**: Automatic scaling based on metrics
- ✅ **Secrets Manager**: Secure credential storage
- ✅ **CloudWatch Logs**: Centralized logging
- ✅ **Container Insights**: Advanced ECS monitoring
- ✅ **High Availability**: Multi-AZ capable

## Key Benefits

### Operational Excellence

- **Zero-downtime deployments**: Rolling updates with ALB
- **Automatic scaling**: Handles traffic spikes automatically
- **Self-healing**: Failed tasks automatically replaced
- **Simplified operations**: No more EC2 patching or maintenance

### Reliability

- **Multi-AZ deployment**: RDS can be deployed across availability zones
- **Automated backups**: 7-day backup retention by default
- **Health checks**: Continuous monitoring of task health
- **Auto-recovery**: Failed instances automatically replaced

### Security

- **Secrets Manager**: Passwords securely stored and rotated
- **Encryption**: RDS storage encrypted by default
- **Isolation**: Security groups prevent cross-traffic
- **IMDSv2**: Only ECS tasks have database access

### Cost Optimization

- **Pay-as-you-go**: Only pay for consumed resources
- **Spot instances**: Optional for non-critical environments
- **Right-sized resources**: Configurable CPU/memory
- **Shutdown on idle**: Dev environment can be paused

## Migration Strategy

### Step 1: Preparation

1. **Backup Current Data**

   - Export current Keycloak realm data
   - Create manual RDS snapshot if using existing database

2. **Review Configuration**

   ```bash
   cd environments/dev/keycloak
   cp keycloak.tfvars.example keycloak.tfvars
   # Edit keycloak.tfvars with your values
   ```

3. **Verify Prerequisites**
   - Ensure VPC exists with subnets in 2+ AZs
   - Confirm AWS credentials are configured
   - Verify Terraform state bucket exists

### Step 2: Deploy New Infrastructure

1. **Initialize Terraform**

   ```bash
   terraform init
   ```

2. **Review Plan**

   ```bash
   terraform plan -var-file=keycloak.tfvars
   ```

3. **Apply Configuration**

   ```bash
   terraform apply -var-file=keycloak.tfvars
   ```

4. **Verify Deployment**

   ```bash
   # Get outputs
   terraform output

   # Check ECS service status
   aws ecs describe-services \
     --cluster dev-keycloak-cluster \
     --services dev-keycloak-service

   # Check ALB health
   aws elbv2 describe-target-health \
     --target-group-arn $(terraform output -raw alb_target_group_arn 2>/dev/null || echo "")
   ```

### Step 3: Data Migration

1. **Export from Old Instance**

   ```bash
   # On old EC2 instance
   keycloak-migration.sh export-realms
   ```

2. **Import to New RDS**
   - Access Keycloak via: `terraform output keycloak_url`
   - Use admin credentials from keycloak.tfvars
   - Import previously exported realms

### Step 4: DNS/Load Balancing

1. **Update DNS**

   - Get ALB DNS: `terraform output alb_dns_name`
   - Update CNAME or Route53 to point to ALB
   - Consider using HTTPS for production

2. **Configure SSL** (Production)
   - Create/import certificate in ACM
   - Add HTTPS listener to ALB
   - Update Keycloak hostname settings

### Step 5: Decommission Old Instance

Once you've verified the new deployment is working:

1. **Verify Traffic**

   - Monitor logs in CloudWatch
   - Check application functionality
   - Validate user authentication

2. **Remove Old Resources**

   ```bash
   # Remove old EC2 instance
   aws ec2 terminate-instances --instance-ids i-08ce3b8248d4f55c3

   # Or leave for 30 days as backup
   ```

## Important Configuration Changes

### Variables

Old variables that are **removed**:

- `security_group_id`
- `subnet_id`
- `ami_id`
- `instance_type`
- `key_name`
- `availability_zone`

New variables that are **required**:

- `keycloak_hostname`
- `keycloak_admin_password`
- `db_password`
- `availability_zones` (list of 2+)

New variables that are **optional**:

- `db_instance_class` (default: db.t3.micro)
- `ecs_cpu` (default: 512)
- `ecs_memory` (default: 1024)
- `ecs_desired_count` (default: 2)

### Security Groups

New security groups created automatically:

- ALB security group (ports 80, 443)
- ECS tasks security group (port 8080)
- RDS security group (port 5432)

**Action Required**: Delete old security group after decommissioning EC2 instance.

### Network Changes

New networking:

- Uses subnets from specified availability zones
- Auto-discovers subnets in VPC
- Requires multi-AZ subnet setup

**Action Required**: Ensure VPC has subnets in at least 2 AZs.

## Rollback Procedure

If you need to revert to the old EC2 instance:

1. **Keep old EC2 instance running** during initial deployment
2. **Monitor new deployment** for 24-48 hours
3. **If issues occur**:

   ```bash
   # Remove new infrastructure
   terraform destroy -var-file=keycloak.tfvars

   # Start up old instance
   aws ec2 start-instances --instance-ids i-08ce3b8248d4f55c3

   # Update DNS to point back to old instance
   ```

## Troubleshooting

### Tasks not becoming healthy

```bash
# Check logs
aws logs tail /ecs/dev-keycloak --follow

# Check task status
aws ecs describe-tasks \
  --cluster dev-keycloak-cluster \
  --tasks $(aws ecs list-tasks --cluster dev-keycloak-cluster --query 'taskArns[0]' --output text)
```

### Database connection errors

```bash
# Verify RDS endpoint
terraform output rds_endpoint

# Check security group rules
aws ec2 describe-security-groups --group-ids sg-xxxxx
```

### High cost unexpectedly

- Check `ecs_max_capacity` setting
- Verify auto-scaling isn't stuck in scaling state
- Review RDS instance size if too large

## Cost Comparison

### Old Setup (EC2)

- t3.medium: ~$30/month
- EBS volume: ~$5/month
- Data transfer: Varies
- **Total: ~$35/month** (minimum)

### New Setup (Fargate Spot + RDS)

- ECS Fargate (2 tasks × 512 CPU): ~$30/month
- RDS db.t3.micro: ~$25/month
- Data transfer: Included in Fargate pricing
- **Total: ~$55/month** (with multi-AZ, higher)

**Note**: Dev environments can use Fargate Spot to reduce costs by 70%.

## Next Steps

1. ✅ Review this migration guide
2. ✅ Prepare keycloak.tfvars
3. ✅ Deploy new infrastructure
4. ✅ Validate functionality
5. ✅ Migrate data
6. ✅ Update DNS
7. ✅ Decommission old instance

## Support & Resources

- [Keycloak Documentation](https://www.keycloak.org/)
- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/best_practices.html)
- [RDS PostgreSQL Guide](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PostgreSQL.html)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## Questions?

For issues or questions:

1. Check CloudWatch Logs: `/ecs/dev-keycloak`
2. Review ECS task status in AWS Console
3. Check Terraform error messages
4. Review README.md for detailed configuration
