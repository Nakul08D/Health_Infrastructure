###################################
# Enroll Web - QA Environment
###################################

locals {
  application_name = "enroll-web"
  log_group_name   = "/ecs/${var.ecs_task_family}"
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
# Security Groups
#############################

# Security Group for ALB
resource "aws_security_group" "alb" {
  name        = var.alb_security_group_name
  description = "Allow access to ALB for enroll-web QA"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP port 81 from anywhere (API)"
    from_port   = 81
    to_port     = 81
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  dynamic "ingress" {
    for_each = var.enable_https ? [1] : []
    content {
      description = "HTTPS from anywhere"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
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

# Security Group for ECS Tasks (Fargate)
resource "aws_security_group" "ecs" {
  name        = "${var.ecs_cluster_name}-ecs-sg"
  description = "Security group for ECS tasks"
  vpc_id      = var.vpc_id

  ingress {
    description     = "Allow traffic from ALB on frontend port"
    from_port       = var.container_port_frontend
    to_port         = var.container_port_frontend
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  ingress {
    description     = "Allow traffic from ALB on API port"
    from_port       = var.container_port_api
    to_port         = var.container_port_api
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_resource_tags, {
    Name = "${var.ecs_cluster_name}-ecs-sg"
  })
}

#############################
# Load Balancer Resources
#############################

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

# Target Group for Frontend (Fargate uses IP target type)
resource "aws_lb_target_group" "frontend" {
  name        = var.target_group_name_frontend
  port        = var.container_port_frontend
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 5
    interval            = 30
    matcher             = "200"
    path                = var.health_check_path_frontend
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  deregistration_delay = 300

  tags = merge(local.common_resource_tags, {
    Name = var.target_group_name_frontend
  })
}

# Target Group for API (Fargate uses IP target type)
resource "aws_lb_target_group" "api" {
  name        = var.target_group_name_api
  port        = var.container_port_api
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 5
    interval            = 30
    matcher             = "200"
    path                = var.health_check_path_api
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  deregistration_delay = 300

  tags = merge(local.common_resource_tags, {
    Name = var.target_group_name_api
  })
}

# ALB Listener - HTTP (Port 80) - Frontend
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}

# ALB Listener - HTTP (Port 81) - API
resource "aws_lb_listener" "http_api" {
  load_balancer_arn = aws_lb.main.arn
  port              = 81
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}

# ALB Listener - HTTPS (Port 443) - Frontend (conditional)
resource "aws_lb_listener" "https" {
  count = var.enable_https ? 1 : 0

  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
  certificate_arn   = var.ssl_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}

#############################
# ECS Task Definition (Fargate)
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

      portMappings = [
        {
          containerPort = var.container_port_frontend
          hostPort      = var.container_port_frontend
          protocol      = "tcp"
          appProtocol   = "http"
          name          = "frontend"
        },
        {
          containerPort = var.container_port_api
          hostPort      = var.container_port_api
          protocol      = "tcp"
          name          = "bff-api"
        }
      ]

      environment = [
        {
          name  = "NODE_ENV"
          value = var.node_env
        },
        {
          name  = "VITE_API_URL"
          value = var.vite_api_url
        },
        {
          name  = "COREAPI_BASE_URL"
          value = var.coreapi_base_url
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.main.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
          "awslogs-create-group"  = "true"
        }
      }
    }
  ])

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_task_family
  })
}

#############################
# ECS Services (Fargate)
#############################

# Frontend Service
resource "aws_ecs_service" "frontend" {
  name            = var.ecs_service_name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.ecs_desired_count_frontend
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
    subnets          = var.alb_subnet_ids
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.frontend.arn
    container_name   = var.container_name
    container_port   = var.container_port_frontend
  }

  health_check_grace_period_seconds = var.health_check_grace_period_seconds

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

# API Service
resource "aws_ecs_service" "api" {
  name            = var.ecs_service_name_api
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.main.arn
  desired_count   = var.ecs_desired_count_api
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
    subnets          = var.alb_subnet_ids
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.api.arn
    container_name   = var.container_name
    container_port   = var.container_port_api
  }

  health_check_grace_period_seconds = var.health_check_grace_period_seconds

  enable_ecs_managed_tags = true
  propagate_tags          = "NONE"

  tags = merge(local.common_resource_tags, {
    Name = var.ecs_service_name_api
  })

  depends_on = [
    aws_lb_listener.http_api
  ]

  lifecycle {
    ignore_changes = [desired_count]
  }
}
