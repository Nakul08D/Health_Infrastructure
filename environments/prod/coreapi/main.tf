locals {
  app_name = "coreapi"
  env      = var.environment
}

# Data sources
data "aws_caller_identity" "current" {}

data "aws_iam_role" "task_execution_role" {
  name = var.task_execution_role_name
}

data "aws_iam_role" "task_role" {
  name = var.task_role_name
}

data "aws_ecr_repository" "coreapi" {
  name = var.ecr_repository_name
}

data "aws_s3_bucket" "app_bucket" {
  bucket = var.s3_bucket_name
}

data "aws_sqs_queue" "job_queue" {
  name = var.sqs_queue_name
}

# ECR Repository (already exists, just import)
resource "aws_ecr_repository" "main" {
  name                 = var.ecr_repository_name
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = false
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = var.ecr_repository_name
    Environment = local.env
  }
}

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "main" {
  name              = var.log_group_name
  retention_in_days = var.log_retention_days

  tags = {
    Name        = var.log_group_name
    Environment = local.env
  }
}

# RDS PostgreSQL Database
resource "aws_db_instance" "main" {
  identifier     = var.db_instance_identifier
  engine         = "postgres"
  engine_version = var.db_engine_version
  db_name        = var.db_name
  username       = var.db_username
  password       = var.db_password

  instance_class        = var.db_instance_class
  allocated_storage     = var.db_allocated_storage
  max_allocated_storage = 1000
  storage_type          = "gp2"
  storage_encrypted     = true

  multi_az               = false
  publicly_accessible    = true
  vpc_security_group_ids = [aws_security_group.rds.id]
  copy_tags_to_snapshot  = true

  backup_retention_period   = 7
  skip_final_snapshot       = true
  final_snapshot_identifier = "${var.db_instance_identifier}-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"

  deletion_protection = true

  performance_insights_enabled = true
  monitoring_interval          = 60
  monitoring_role_arn          = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/rds-monitoring-role"

  tags = {
    Name        = var.db_instance_identifier
    Environment = local.env
  }

  lifecycle {
    ignore_changes = [
      final_snapshot_identifier,
      password
    ]
  }
}

# Security Group for RDS
resource "aws_security_group" "rds" {
  name        = "${local.app_name}-rds-${local.env}"
  description = "Security group for ${local.app_name} RDS database"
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

  tags = {
    Name        = "${local.app_name}-rds-${local.env}"
    Environment = local.env
  }

  lifecycle {
    ignore_changes = [name, description, ingress]
  }
}

# Security Group for ECS Tasks
resource "aws_security_group" "ecs_tasks" {
  name        = "${local.app_name}-ecs-tasks-${local.env}"
  description = "Security group for ${local.app_name} ECS tasks"
  vpc_id      = var.vpc_id

  ingress {
    description     = "HTTP from ALB"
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

  tags = {
    Name        = "${local.app_name}-ecs-tasks-${local.env}"
    Environment = local.env
  }
}

# Security Group for ALB
resource "aws_security_group" "alb" {
  name        = "${local.app_name}-alb-${local.env}"
  description = "Security group for ${local.app_name} ALB"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from internet"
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

  tags = {
    Name        = "${local.app_name}-alb-${local.env}"
    Environment = local.env
  }

  lifecycle {
    ignore_changes = [name, description]
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = var.alb_name
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = var.alb_subnet_ids

  enable_deletion_protection = false
  enable_http2               = true

  tags = {
    Name        = var.alb_name
    Environment = local.env
  }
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
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 300
    path                = var.health_check_path
    protocol            = "HTTP"
    matcher             = "200"
  }

  deregistration_delay = 300

  tags = {
    Name        = var.target_group_name
    Environment = local.env
  }
}

# HTTP Listener
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

# HTTPS Listener
resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

# ECS Cluster
resource "aws_ecs_cluster" "main" {
  name = var.ecs_cluster_name

  setting {
    name  = "containerInsights"
    value = "disabled"
  }

  tags = {
    Name        = var.ecs_cluster_name
    Environment = local.env
  }
}

# ECS Task Definition
resource "aws_ecs_task_definition" "main" {
  family                   = var.ecs_task_family
  network_mode             = "bridge"
  requires_compatibilities = ["EC2"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = data.aws_iam_role.task_execution_role.arn
  task_role_arn            = data.aws_iam_role.task_role.arn

  runtime_platform {
    cpu_architecture        = "X86_64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([
    {
      name      = var.container_name
      image     = "${data.aws_ecr_repository.coreapi.repository_url}:${var.ecr_image_tag}"
      cpu       = 0
      memory    = tonumber(var.ecs_task_memory)
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = 0
          protocol      = "tcp"
          name          = "core-api"
          appProtocol   = "http"
        }
      ]

      environment = [
        {
          name  = "API_HOST"
          value = "0.0.0.0"
        },
        {
          name  = "API_PORT"
          value = "8000"
        },
        {
          name  = "AWS_REGION"
          value = var.aws_region
        },
        {
          name  = "CMS_BASE_URL"
          value = "https://hpms.cms.gov"
        },
        {
          name  = "CMS_SECRET_NAME"
          value = "connecture-cms-key"
        },
        {
          name  = "CORS_ALLOWED_ORIGINS"
          value = "https://enroll.healthy-ms.com,http://directory-web-prod-alb-1705913179.us-east-1.elb.amazonaws.com"
        },
        {
          name  = "DATABASE_URL"
          value = "postgresql://${var.db_username}:${var.db_password}@${aws_db_instance.main.endpoint}/${var.db_name}"
        },
        {
          name  = "DB_LOCK_TIMEOUT",
          value = "120s"
        },
        {
          name  = "DEBUG"
          value = "true"
        },
        {
          name  = "ENVIRONMENT"
          value = "Production"
        },
        {
          name  = "ETL_BATCH_SIZE"
          value = "5000"
        },
        {
          name  = "ETL_DATA_PATH"
          value = "./data"
        },
        {
          name  = "ETL_LOG_LEVEL"
          value = "DEBUG"
        },
        {
          name  = "KEYCLOAK_CLIENT_ID"
          value = "fastapi-client"
        },
        {
          name  = "KEYCLOAK_CLIENT_SECRET"
          value = "MLYqpWVl0tL7qZxldAMaAik23NuByVBy"
        },
        {
          name  = "KEYCLOAK_REALM"
          value = "master"
        },
        {
          name  = "KEYCLOAK_URL"
          value = "https://keymaster-dev.qualexahealthcare.com/"
        },
        {
          name  = "LOG_LEVEL"
          value = "DEBUG"
        },
        {
          name  = "S3_BUCKET"
          value = var.s3_bucket_name
        },
        {
          name  = "SQS_JOB_QUEUE_URL"
          value = data.aws_sqs_queue.job_queue.url
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.main.name
          "mode"                  = "non-blocking"
          "awslogs-create-group"  = "true"
          "max-buffer-size"       = "25m"
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  lifecycle {
    ignore_changes = [
      container_definitions
    ]
  }

  tags = {
    Name        = var.ecs_task_family
    Environment = local.env
  }
}

# ECS Service
resource "aws_ecs_service" "main" {
  name            = var.ecs_service_name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.ecs_desired_count
  launch_type     = "EC2"

  availability_zone_rebalancing      = "ENABLED"
  deployment_maximum_percent         = 200
  deployment_minimum_healthy_percent = 100
  enable_execute_command             = false

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.main.arn
    container_name   = var.container_name
    container_port   = var.container_port
  }

  ordered_placement_strategy {
    type  = "spread"
    field = "attribute:ecs.availability-zone"
  }

  ordered_placement_strategy {
    type  = "spread"
    field = "instanceId"
  }

  health_check_grace_period_seconds = var.health_check_grace_period
  enable_ecs_managed_tags           = true
  propagate_tags                    = "NONE"

  lifecycle {
    ignore_changes = [
      task_definition,
      desired_count
    ]
  }

  tags = {
    Name        = var.ecs_service_name
    Environment = local.env
  }
}
