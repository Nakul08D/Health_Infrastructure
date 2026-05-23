###################################
# Directory Web - QA Environment
###################################

locals {
  application_name = "directory-web"
  log_group_name   = "/ecs/${var.task_family}"
  common_resource_tags = {
    Environment = var.environment
    Application = local.application_name
    ManagedBy   = "Terraform"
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

data "aws_iam_role" "ecs_task_execution_role" {
  name = var.task_execution_role_name
}

#############################
# Container registry
#############################

resource "aws_ecr_repository" "directory_web" {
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
# Security Group for ALB
#############################

resource "aws_security_group" "alb" {
  name        = var.alb_security_group_name
  description = "Allow access to ALB for Directory Web QA"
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

#############################
# Security Group for ECS Tasks
#############################

resource "aws_security_group" "ecs_tasks" {
  name        = var.ecs_security_group_name
  description = "Security group for Directory Web QA ECS tasks"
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

#############################
# Application Load Balancer
#############################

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

#############################
# Target Group
#############################

resource "aws_lb_target_group" "main" {
  name        = var.target_group_name
  port        = 80
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 5
    interval            = 30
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

#############################
# ALB Listeners
#############################

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

resource "aws_lb_listener" "https" {
  count             = var.enable_https ? 1 : 0
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
  certificate_arn   = var.certificate_arn != "" ? var.certificate_arn : var.ssl_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

#############################
# CloudWatch Log Group
#############################

resource "aws_cloudwatch_log_group" "ecs_logs" {
  name              = local.log_group_name
  retention_in_days = var.log_retention_days

  tags = merge(local.common_resource_tags, {
    Name = local.log_group_name
  })
}

#############################
# ECS Cluster
#############################

resource "aws_ecs_cluster" "main" {
  name = var.cluster_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = merge(local.common_resource_tags, {
    Name = var.cluster_name
  })
}

#############################
# ECS Task Definition
#############################

resource "aws_ecs_task_definition" "main" {
  family                   = var.task_family
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  task_role_arn            = data.aws_iam_role.ecs_task_execution_role.arn
  execution_role_arn       = data.aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
      name      = var.container_name
      image     = "${aws_ecr_repository.directory_web.repository_url}:${var.ecr_image_tag}"
      cpu       = 0
      memory    = var.container_memory
      essential = true

      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = var.container_port
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "VITE_ENCRYPTION_KEY"
          value = var.vite_encryption_key
        },
        {
          name  = "VITE_KEYCLOAK_REALM"
          value = var.vite_keycloak_realm
        },
        {
          name  = "VITE_COREAPI_BASE_URL"
          value = var.vite_coreapi_base_url
        },
        {
          name  = "VITE_KEYCLOAK_URL"
          value = var.vite_keycloak_url
        },
        {
          name  = "VITE_KEYCLOAK_CLIENT_ID"
          value = var.vite_keycloak_client_id
        },
        {
          name  = "VITE_KEYCLOAK_REDIRECT_URI"
          value = var.vite_keycloak_redirect_uri
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs_logs.name
          "awslogs-create-group"  = "true"
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = merge(local.common_resource_tags, {
    Name = var.task_family
  })
}

#############################
# ECS Service
#############################

resource "aws_ecs_service" "main" {
  name            = var.service_name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  deployment_maximum_percent         = 200
  deployment_minimum_healthy_percent = 100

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

  health_check_grace_period_seconds = var.health_check_grace_period

  enable_execute_command  = false
  enable_ecs_managed_tags = true
  propagate_tags          = "NONE"

  tags = merge(local.common_resource_tags, {
    Name = var.service_name
  })

  depends_on = [
    aws_lb_listener.http
  ]

  lifecycle {
    ignore_changes = [desired_count]
  }
}

#############################
# Secrets Manager Secret
#############################

resource "aws_secretsmanager_secret" "directory_web_env" {
  name                    = "${var.app_name}-${var.environment}"
  description             = "Environment variables for Directory Web QA application"
  recovery_window_in_days = 7

  tags = merge(local.common_resource_tags, {
    Name = "${var.app_name}-${var.environment}"
  })
}

resource "aws_secretsmanager_secret_version" "directory_web_env" {
  secret_id = aws_secretsmanager_secret.directory_web_env.id
  secret_string = jsonencode({
    VITE_API_URL                    = var.vite_api_url
    VITE_COREAPI_BASE_URL           = var.vite_coreapi_base_url
    VITE_ENCRYPTION_KEY             = var.vite_encryption_key
    VITE_CMS_PROVIDER_DIRECTORY_URL = var.vite_cms_provider_directory_url
  })
}
