############################################
# data-pipelines-python (QA) - Infrastructure
############################################

locals {
  application_name = "data-pipelines-python"
  log_group_name   = "/ecs/${var.ecs_task_family}"
  common_resource_tags = {
    Environment = var.environment
    Application = local.application_name
    ManagedBy   = "Terraform"
  }
}

#############################
# Data sources (existing infra)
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
# Secrets Manager
#############################

resource "aws_secretsmanager_secret" "dp" {
  name        = var.secrets_manager_secret_name
  description = "Data Pipelines Python QA configuration secrets"

  tags = merge(local.common_resource_tags, {
    Name = var.secrets_manager_secret_name
  })
}

resource "aws_secretsmanager_secret_version" "dp" {
  secret_id     = aws_secretsmanager_secret.dp.id
  secret_string = jsonencode(var.secret_values)
}

#############################
# Container registry
#############################

resource "aws_ecr_repository" "main" {
  name                 = var.ecr_repository_name
  image_tag_mutability = var.ecr_image_tag_mutability

  image_scanning_configuration { scan_on_push = var.ecr_scan_on_push }
  encryption_configuration { encryption_type = "AES256" }

  tags = merge(local.common_resource_tags, { Name = var.ecr_repository_name })
}

#############################
# CloudWatch logs
#############################

resource "aws_cloudwatch_log_group" "main" {
  name              = local.log_group_name
  retention_in_days = var.log_retention_days
  tags              = merge(local.common_resource_tags, { Name = "${var.ecs_task_family}-logs" })
}

#############################
# IAM Role (referenced from shared)
#############################

data "aws_iam_role" "ecs_task_execution_role" {
  name = var.task_execution_role_name
}

#############################
# ECS Cluster
#############################

resource "aws_ecs_cluster" "main" {
  name = var.ecs_cluster_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = merge(local.common_resource_tags, { Name = var.ecs_cluster_name })
}

#############################
# Security Group for ECS Tasks
#############################

resource "aws_security_group" "ecs_tasks" {
  name        = var.ecs_security_group_name
  description = "Security group for Data Pipelines Python QA ECS tasks"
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

  tags = merge(local.common_resource_tags, { Name = var.ecs_security_group_name })

  lifecycle {
    create_before_destroy = true
  }
}

#############################
# Load Balancer & Target Group
#############################

resource "aws_security_group" "alb" {
  name        = var.alb_security_group_name
  description = "Allow access to Data Pipelines Python QA ALB"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.main.cidr_block]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_resource_tags, { Name = var.alb_security_group_name })
}

resource "aws_lb" "main" {
  name                       = var.alb_name
  internal                   = true
  load_balancer_type         = "application"
  security_groups            = [aws_security_group.alb.id]
  subnets                    = var.alb_subnet_ids
  enable_http2               = true
  enable_deletion_protection = false
  tags                       = merge(local.common_resource_tags, { Name = var.alb_name })
}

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
  tags                 = merge(local.common_resource_tags, { Name = var.target_group_name })
}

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
  certificate_arn   = var.ssl_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

# HTTP listener on 443 for EventBridge API Destinations (no certificate required)
resource "aws_lb_listener" "https_no_cert" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
}

#############################
# Task Definition
#############################

resource "aws_ecs_task_definition" "main" {
  family                   = var.ecs_task_family
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = data.aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = data.aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
      name      = var.container_name
      image     = "${aws_ecr_repository.main.repository_url}:${var.docker_image_tag}"
      essential = true
      portMappings = [{
        containerPort = var.container_port
        hostPort      = var.container_port
        protocol      = "tcp"
      }]
      environment = concat(
        [
          {
            name  = "ENABLE_CIGNA_CLAIMS_JOB"
            value = "true"
          }
        ],
        [for kv in var.extra_environment : { name = kv.name, value = kv.value }]
      )
      secrets = [for k in var.secret_keys : { name = k, valueFrom = "${aws_secretsmanager_secret.dp.arn}:${k}::" }]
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

  tags = merge(local.common_resource_tags, { Name = var.ecs_task_family })
}

#############################
# ECS Service
#############################

resource "aws_ecs_service" "main" {
  name            = var.ecs_service_name
  cluster         = aws_ecs_cluster.main.arn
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

  depends_on = [
    aws_lb_listener.http
  ]

  tags = merge(local.common_resource_tags, { Name = var.ecs_service_name })

  lifecycle { ignore_changes = [desired_count] }
}
