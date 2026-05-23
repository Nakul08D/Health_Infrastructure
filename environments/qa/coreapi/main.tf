###################################
# CoreAPI - Existing AWS Resources
###################################

locals {
  application_name     = "coreapi"
  log_group_name       = var.log_group_name
  cors_allowed_origins = join(",", var.cors_allowed_origins)
  s3_bucket            = "qhs-xfer-qa"
  secret_prefix        = "/qualexa/${var.environment}"
  # Construct ECR image URL if container_image is not provided
  ecr_image_url = var.container_image != "" ? var.container_image : "${var.aws_account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.ecr_repository_name}:${var.docker_image_tag}"
  common_resource_tags = {
    Environment = var.environment
    Application = local.application_name
    ManagedBy   = "Terraform"
  }
}

############################################
# IAM policy documents used in this module
############################################

data "aws_iam_policy_document" "ecs_task_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "ecs_task_execution_secrets" {
  statement {
    sid     = "ReadContainerSecrets"
    effect  = "Allow"
    actions = ["secretsmanager:GetSecretValue"]
    resources = [
      "arn:aws:secretsmanager:${var.aws_region}:${var.aws_account_id}:secret:${var.database_secret_name}*"
    ]
  }
}

data "aws_iam_policy_document" "ecs_task_role_inline" {
  statement {
    sid    = "ReadWriteCoreapiBucket"
    effect = "Allow"
    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:ListBucket"
    ]
    resources = [
      "arn:aws:s3:::${local.s3_bucket}",
      "arn:aws:s3:::${local.s3_bucket}/*"
    ]
  }

  statement {
    sid    = "CoreAPIJobRunnerSQS"
    effect = "Allow"
    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:GetQueueAttributes",
      "sqs:ChangeMessageVisibility"
    ]
    resources = [
      "arn:aws:sqs:${var.aws_region}:${var.aws_account_id}:QHSCOREAPIJOBRUNNER-QA"
    ]
  }
}

data "aws_secretsmanager_secret" "database_url" {
  count = var.manage_db_secret ? 0 : 1
  name  = var.database_secret_name
}

#############################
# Data sources
#############################

data "aws_vpc" "main" {
  id = var.vpc_id
}

data "aws_subnets" "main" {
  filter {
    name   = "vpc-id"
    values = [var.vpc_id]
  }
}

#############################
# Container registry
#############################

resource "aws_ecr_repository" "main" {
  name                 = var.ecr_repository_name
  image_tag_mutability = var.ecr_image_tag_mutability

  image_scanning_configuration {
    scan_on_push = var.ecr_scan_on_push
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = merge(local.common_resource_tags, {
    Name = var.ecr_repository_name
  })
}

#############################
# CloudWatch logs
#############################

resource "aws_cloudwatch_log_group" "main" {
  name              = local.log_group_name
  retention_in_days = var.log_retention_days

  tags = merge(local.common_resource_tags, {
    Name = "${var.ecs_task_family}-logs"
  })
}

########################################
# IAM role (shared execution/task role)
########################################

data "aws_iam_role" "ecs_task_execution_role" {
  name = var.task_execution_role_name
}

#############################
# SSM Parameters for app env
#############################

resource "aws_ssm_parameter" "node_env" {
  name  = "${local.secret_prefix}/node_env"
  type  = "String"
  value = var.node_env_value

  tags = merge(local.common_resource_tags, {
    Name = "${local.secret_prefix}/node_env"
  })
}

resource "aws_ssm_parameter" "log_level" {
  name  = "${local.secret_prefix}/log_level"
  type  = "String"
  value = var.log_level_value

  tags = merge(local.common_resource_tags, {
    Name = "${local.secret_prefix}/log_level"
  })
}

resource "aws_ssm_parameter" "aws_region" {
  name  = "${local.secret_prefix}/aws_region"
  type  = "String"
  value = var.aws_region_value

  tags = merge(local.common_resource_tags, {
    Name = "${local.secret_prefix}/aws_region"
  })
}

#############################
# IAM Task Role
#############################

resource "aws_iam_role" "ecs_task_role" {
  name               = "${var.task_role_name}-${var.environment}"
  assume_role_policy = data.aws_iam_policy_document.ecs_task_assume_role.json

  tags = merge(local.common_resource_tags, {
    Name = "${var.task_role_name}-${var.environment}"
  })
}

resource "aws_iam_role_policy" "ecs_task_role_inline" {
  name   = "${var.task_role_name}-inline-policy-${var.environment}"
  role   = aws_iam_role.ecs_task_role.id
  policy = data.aws_iam_policy_document.ecs_task_role_inline.json
}

#############################
# Compute (ECS)
#############################

# Security Group for ECS Tasks
resource "aws_security_group" "ecs_tasks" {
  name        = var.ecs_security_group_name
  description = "Security group for CoreAPI ECS tasks"
  vpc_id      = var.vpc_id

  ingress {
    description     = "Allow traffic from ALB"
    from_port       = var.container_port
    to_port         = var.container_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_security_group_name
  })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_ecs_cluster" "main" {
  name = var.ecs_cluster_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_cluster_name
  })
}

#############################
# Load Balancer Resources
#############################

# Security Group for ALB
resource "aws_security_group" "alb" {
  name        = var.alb_security_group_name
  description = "Security group for Application Load Balancer"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_resource_tags, {
    Name = var.alb_security_group_name
  })

  lifecycle {
    create_before_destroy = true
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = var.alb_name
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.alb_subnet_ids

  enable_deletion_protection = false
  enable_http2               = true
  enable_xff_client_port     = false
  ip_address_type            = "ipv4"

  tags = merge(local.common_resource_tags, {
    Name = var.alb_name
  })

  depends_on = [aws_security_group.alb]
}

# Target Group
resource "aws_lb_target_group" "main" {
  name        = var.target_group_name
  port        = 80
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = var.health_check_interval
    matcher             = "200"
    path                = var.health_check_path
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  deregistration_delay = 300

  tags = merge(local.common_resource_tags, {
    Name = var.target_group_name
  })
}

# ALB Listener - HTTP
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

# ALB Listener - HTTPS
resource "aws_lb_listener" "https" {
  count             = var.enable_https ? 1 : 0
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
  certificate_arn   = var.ssl_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

#############################
# ECS Task Definition
#############################

resource "aws_ecs_task_definition" "main" {
  family                   = var.ecs_task_family
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = data.aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name   = var.container_name
      image  = local.ecr_image_url
      cpu    = tonumber(var.ecs_task_cpu)
      memory = tonumber(var.ecs_task_memory)
      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = var.container_port
          protocol      = "tcp"
        }
      ]
      essential = true
      environment = [
        {
          name  = "API_HOST"
          value = var.api_host
        },
        {
          name  = "API_PORT"
          value = tostring(var.api_port)
        },
        {
          name  = "ENVIRONMENT"
          value = var.container_env
        },
        {
          name  = "DEBUG"
          value = var.debug
        },
        {
          name  = "S3_BUCKET"
          value = local.s3_bucket
        },
        {
          name  = "CORS_ALLOWED_ORIGINS"
          value = local.cors_allowed_origins
        },
        {
          name  = "AWS_REGION"
          value = var.aws_region
        },
        {
          name  = "CMS_BASE_URL"
          value = var.cms_base_url
        },
        {
          name  = "CMS_SECRET_NAME"
          value = var.cms_secret_name
        },
        {
          name  = "KEYCLOAK_CLIENT_ID"
          value = var.keycloak_client_id
        },
        {
          name  = "KEYCLOAK_REALM"
          value = var.keycloak_realm
        },
        {
          name  = "KEYCLOAK_URL"
          value = var.keycloak_url
        },
        {
          name  = "ETL_BATCH_SIZE"
          value = tostring(var.etl_batch_size)
        },
        {
          name  = "ETL_DATA_PATH"
          value = var.etl_data_path
        },
        {
          name  = "ETL_LOG_LEVEL"
          value = var.etl_log_level
        },
        {
          name  = "LOG_LEVEL"
          value = var.log_level
        },
        {
          name  = "SQS_JOB_QUEUE_URL"
          value = var.sqs_job_queue_url
        }
      ]
      mountPoints = []
      volumesFrom = []
      secrets = [
        {
          name      = "DATABASE_URL"
          valueFrom = var.manage_db_secret ? "${aws_secretsmanager_secret.database[0].arn}:DATABASE_URL::" : "${data.aws_secretsmanager_secret.database_url[0].arn}:DATABASE_URL::"
        },
        {
          name      = "KEYCLOAK_CLIENT_SECRET"
          valueFrom = "arn:aws:secretsmanager:us-west-1:529088256236:secret:coreapi-qa-keycloak-client-secret-iTMa7B"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = local.log_group_name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
      systemControls = []
    }
  ])

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_task_family
  })
}

resource "aws_ecs_service" "main" {
  name            = var.ecs_service_name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.ecs_desired_count
  launch_type     = "FARGATE"

  deployment_maximum_percent         = 200
  deployment_minimum_healthy_percent = 100
  enable_execute_command             = false
  force_new_deployment               = true

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.ecs_tasks.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.main.arn
    container_name   = var.container_name
    container_port   = var.container_port
  }

  health_check_grace_period_seconds = var.health_check_grace_period_seconds

  enable_ecs_managed_tags = true
  propagate_tags          = "NONE"

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_service_name
  })

  depends_on = [
    aws_lb_listener.http
  ]

  lifecycle {
    ignore_changes = [desired_count]
  }
}

#############################
# Database (RDS - imported)
#############################

# Security Group for RDS
resource "aws_security_group" "rds" {
  name        = var.rds_security_group_name
  description = "Security group for CoreAPI RDS database"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from ECS tasks"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs_tasks.id]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_resource_tags, {
    Name = var.rds_security_group_name
  })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_db_instance" "coreapi_db" {
  identifier                 = var.db_identifier
  db_name                    = var.db_name
  engine                     = "postgres"
  engine_version             = var.db_engine_version
  instance_class             = var.db_instance_class
  allocated_storage          = var.db_allocated_storage
  storage_type               = var.db_storage_type
  iops                       = var.db_iops
  storage_throughput         = var.db_storage_throughput
  publicly_accessible        = var.db_publicly_accessible
  vpc_security_group_ids     = [aws_security_group.rds.id]
  db_subnet_group_name       = var.db_subnet_group_name
  username                   = var.db_master_username
  password                   = var.db_master_password
  backup_retention_period    = var.db_backup_retention_period
  backup_window              = var.db_preferred_backup_window
  maintenance_window         = var.db_preferred_maintenance_window
  multi_az                   = var.db_multi_az
  storage_encrypted          = true
  kms_key_id                 = var.db_kms_key_id
  auto_minor_version_upgrade = true
  skip_final_snapshot        = true
  deletion_protection        = false
  apply_immediately          = true

  lifecycle {
    ignore_changes = [password]
  }

  tags = merge(local.common_resource_tags, {
    Name         = var.db_identifier
    Service      = "coreapi"
    Owner        = "platform-team"
    Organization = "qualexa"
  })
}

#############################
# Optional DB secret managed by TF
#############################

resource "aws_secretsmanager_secret" "database" {
  count       = var.manage_db_secret ? 1 : 0
  name        = var.database_secret_name
  description = "CoreAPI QA database URL"

  tags = merge(local.common_resource_tags, {
    Name = var.database_secret_name
  })
}

resource "aws_secretsmanager_secret_version" "database" {
  count     = var.manage_db_secret ? 1 : 0
  secret_id = aws_secretsmanager_secret.database[0].id
  secret_string = jsonencode({
    DATABASE_URL = var.db_url_secret_string
  })
}
