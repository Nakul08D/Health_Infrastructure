###################################
# CoreAPI - Existing AWS Resources
###################################

locals {
  application_name     = "coreapi"
  log_group_name       = "/ecs/${var.ecs_task_family}"
  cors_allowed_origins = join(",", var.cors_allowed_origins)
  s3_bucket            = "qhs-xfer"
  common_resource_tags = {
    Environment = var.environment
    Application = local.application_name
    ManagedBy   = "Terraform"
  }
}

#############################
# Secrets Manager data
#############################

data "aws_secretsmanager_secret" "database" {
  name = var.database_secret_name
}

data "aws_secretsmanager_secret_version" "database_current" {
  secret_id = data.aws_secretsmanager_secret.database.id
}

data "aws_secretsmanager_secret" "keycloak" {
  name = var.keycloak_secret_name
}

data "aws_secretsmanager_secret_version" "keycloak_current" {
  secret_id = data.aws_secretsmanager_secret.keycloak.id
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
      data.aws_secretsmanager_secret.database.arn,
      data.aws_secretsmanager_secret.keycloak.arn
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
# Compute (ECS)
#############################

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
  description = "Allow access to ALB"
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
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_resource_tags, {
    Name = var.alb_security_group_name
  })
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
}

# Target Group
resource "aws_lb_target_group" "main" {
  name        = var.target_group_name
  port        = 80
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "instance"

  health_check {
    enabled             = true
    healthy_threshold   = 5
    interval            = 300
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
  network_mode             = "bridge"
  requires_compatibilities = ["EC2"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = data.aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = data.aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
      name      = var.container_name
      image     = "${aws_ecr_repository.main.repository_url}:${var.docker_image_tag}"
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = 0
          protocol      = "tcp"
          appProtocol   = "http"
          name          = "core-api"
        }
      ]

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
          name  = "CORS_ALLOWED_ORIGINS"
          value = local.cors_allowed_origins
        },
        {
          name  = "DEBUG"
          value = var.debug
        },
        {
          name  = "ENVIRONMENT"
          value = var.container_env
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
          name  = "LOG_LEVEL"
          value = var.log_level
        },
        {
          name  = "S3_BUCKET_NAME"
          value = local.s3_bucket
        },
        {
          name  = "SQS_JOB_QUEUE_URL"
          value = var.sqs_job_queue_url
        }
      ]

      secrets = [
        {
          name      = "DATABASE_URL"
          valueFrom = "${data.aws_secretsmanager_secret.database.arn}:DATABASE_URL::"
        },
        {
          name      = "KEYCLOAK_CLIENT_SECRET"
          valueFrom = data.aws_secretsmanager_secret_version.keycloak_current.arn
        }
      ]

      healthCheck = {
        command     = ["CMD-SHELL", "curl -f http://localhost:${var.container_port}${var.health_check_path} || exit 1"]
        interval    = var.health_check_interval
        timeout     = var.health_check_timeout
        retries     = var.health_check_retries
        startPeriod = var.health_check_start_period
      }

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.main.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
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
  launch_type     = "EC2"

  deployment_maximum_percent         = 200
  deployment_minimum_healthy_percent = 100
  enable_execute_command             = false
  force_new_deployment               = true

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.main.arn
    container_name   = var.container_name
    container_port   = var.container_port
  }

  health_check_grace_period_seconds = var.health_check_grace_period_seconds

  ordered_placement_strategy {
    type  = "spread"
    field = "attribute:ecs.availability-zone"
  }

  ordered_placement_strategy {
    type  = "spread"
    field = "instanceId"
  }

  enable_ecs_managed_tags = true
  propagate_tags          = "NONE"

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_service_name
  })

  depends_on = [
    aws_lb_listener.http,
    aws_lb_listener.https
  ]

  lifecycle {
    ignore_changes = [desired_count]
  }
}
