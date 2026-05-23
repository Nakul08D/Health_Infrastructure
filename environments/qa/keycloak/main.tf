# Main Terraform configuration for Keycloak - QA Environment
# Sustainable production-ready deployment using ECS Fargate + RDS + ALB

# Data source for existing VPC
data "aws_vpc" "main" {
  id = var.vpc_id
}

# Data source for existing subnets (used for ECS tasks)
data "aws_subnets" "keycloak" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  filter {
    name   = "availability-zone"
    values = var.availability_zones
  }
}

# Security Group for ALB
resource "aws_security_group" "alb" {
  name        = "${var.environment}-keycloak-alb-sg"
  description = "Security group for Keycloak ALB"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  dynamic "ingress" {
    for_each = var.acm_certificate_arn != "" ? [1] : []
    content {
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.environment}-keycloak-alb-sg"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Security Group for ECS Tasks
resource "aws_security_group" "ecs_tasks" {
  name        = "${var.environment}-keycloak-ecs-sg"
  description = "Security group for Keycloak ECS tasks"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  # Allow JGroups clustering communication between Keycloak tasks
  ingress {
    from_port = 7800
    to_port   = 7800
    protocol  = "tcp"
    self      = true
  }

  ingress {
    from_port = 7800
    to_port   = 7800
    protocol  = "udp"
    self      = true
  }

  # Allow ALB to reach management port 9000 for health checks
  ingress {
    from_port       = 9000
    to_port         = 9000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.environment}-keycloak-ecs-sg"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Security Group for RDS Database
resource "aws_security_group" "rds" {
  name        = "${var.environment}-keycloak-rds-sg"
  description = "Security group for Keycloak RDS database"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs_tasks.id]
  }

  # Explicitly deny all egress - RDS doesn't need outbound internet access
  # This overrides the default allow-all egress rule

  tags = {
    Name        = "${var.environment}-keycloak-rds-sg"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# RDS Subnet Group
resource "aws_db_subnet_group" "keycloak" {
  name       = "${var.environment}-keycloak-db-subnet-group"
  subnet_ids = data.aws_subnets.keycloak.ids

  tags = {
    Name        = "${var.environment}-keycloak-db-subnet-group"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# RDS PostgreSQL Database
resource "aws_db_instance" "keycloak" {
  identifier     = "${var.environment}-keycloak-db"
  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage = var.db_allocated_storage
  storage_encrypted = true
  storage_type      = "gp3"
  # Note: gp3 baseline is 3000 IOPS, but db.t3.micro may not deliver full performance
  # Custom IOPS requires >= 400 GB storage. For smaller storage, use default baseline.
  iops                   = var.db_iops
  multi_az               = var.db_multi_az
  publicly_accessible    = false
  db_subnet_group_name   = aws_db_subnet_group.keycloak.name
  vpc_security_group_ids = [aws_security_group.rds.id]

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  backup_retention_period = var.db_backup_retention_days
  backup_window           = "03:00-04:00"
  maintenance_window      = "mon:04:00-mon:05:00"

  # Skip final snapshot for qa environment to speed up teardown
  # For production, always create a final snapshot before deletion
  skip_final_snapshot   = var.environment == "qa" ? true : false
  copy_tags_to_snapshot = true

  enabled_cloudwatch_logs_exports = ["postgresql"]

  tags = {
    Name        = "${var.environment}-keycloak-db"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# CloudWatch Log Group for ECS
resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.environment}-keycloak"
  retention_in_days = var.log_retention_days

  tags = {
    Name        = "${var.environment}-keycloak-logs"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ECS Cluster
resource "aws_ecs_cluster" "keycloak" {
  name = "${var.environment}-keycloak-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name        = "${var.environment}-keycloak-cluster"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ECS Cluster Capacity Providers
resource "aws_ecs_cluster_capacity_providers" "keycloak" {
  cluster_name = aws_ecs_cluster.keycloak.name

  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    base              = 1
    weight            = 100
    capacity_provider = "FARGATE"
  }
}

# IAM Role for ECS Task Execution
resource "aws_iam_role" "ecs_task_execution_role" {
  name = "${var.environment}-keycloak-ecs-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.environment}-keycloak-ecs-task-execution-role"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Attach ECS Task Execution Policy
resource "aws_iam_role_policy_attachment" "ecs_task_execution_role_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# IAM Policy for Secrets Manager access
resource "aws_iam_role_policy" "ecs_task_execution_secrets" {
  name = "${var.environment}-keycloak-ecs-secrets-access"
  role = aws_iam_role.ecs_task_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = [
          aws_secretsmanager_secret.db_password.arn,
          aws_secretsmanager_secret.admin_password.arn
        ]
      }
    ]
  })
}

# ECS Task Definition
resource "aws_ecs_task_definition" "keycloak" {
  family                   = "${var.environment}-keycloak"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.ecs_cpu
  memory                   = var.ecs_memory
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
      name      = "keycloak"
      image     = var.keycloak_image
      essential = true

      # Explicitly start Keycloak; without args the image exits after printing help
      command = ["start"]

      portMappings = [
        {
          containerPort = 8080
          hostPort      = 8080
          protocol      = "tcp"
        },
        {
          containerPort = 7800
          hostPort      = 7800
          protocol      = "tcp"
        },
        {
          containerPort = 9000
          hostPort      = 9000
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "KC_DB"
          value = "postgres"
        },
        {
          name  = "KC_DB_URL"
          value = "jdbc:postgresql://${aws_db_instance.keycloak.endpoint}/${var.db_name}"
        },
        {
          name  = "KC_DB_USERNAME"
          value = var.db_username
        },
        {
          name  = "KC_HOSTNAME"
          value = var.keycloak_hostname
        },
        {
          name  = "KC_HOSTNAME_STRICT"
          value = "false"
        },
        {
          name  = "KC_PROXY_HEADERS"
          value = "xforwarded"
        },
        {
          name  = "KC_HTTP_ENABLED"
          value = "true"
        },
        {
          name  = "KC_HTTP_MANAGEMENT_HOST"
          value = "0.0.0.0"
        },
        {
          name  = "KC_HTTP_MANAGEMENT_ENABLED"
          value = "true"
        },
        {
          name  = "KC_HTTP_MANAGEMENT_PORT"
          value = "9000"
        },
        {
          name  = "KC_METRICS_ENABLED"
          value = "true"
        },
        {
          name  = "KEYCLOAK_ADMIN"
          value = var.keycloak_admin_user
        },
        {
          name  = "KC_HEALTH_ENABLED"
          value = "true"
        }
      ]

      secrets = [
        {
          name      = "KC_DB_PASSWORD"
          valueFrom = aws_secretsmanager_secret_version.db_password.arn
        },
        {
          name      = "KEYCLOAK_ADMIN_PASSWORD"
          valueFrom = aws_secretsmanager_secret_version.admin_password.arn
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  tags = {
    Name        = "${var.environment}-keycloak-task-def"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Secrets Manager Secret for DB Password
resource "aws_secretsmanager_secret" "db_password" {
  name                    = "${var.environment}-keycloak-db-password"
  recovery_window_in_days = var.environment == "qa" ? 7 : 30

  tags = {
    Name        = "${var.environment}-keycloak-db-password"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = var.db_password
}

# Secrets Manager Secret for Admin Password
resource "aws_secretsmanager_secret" "admin_password" {
  name                    = "${var.environment}-keycloak-admin-password"
  recovery_window_in_days = var.environment == "qa" ? 7 : 30

  tags = {
    Name        = "${var.environment}-keycloak-admin-password"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

resource "aws_secretsmanager_secret_version" "admin_password" {
  secret_id     = aws_secretsmanager_secret.admin_password.id
  secret_string = var.keycloak_admin_password
}

# Application Load Balancer
# Note: ALB names are limited to 32 characters by AWS
resource "aws_lb" "keycloak" {
  name               = "${var.environment}-keycloak-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]

  enable_deletion_protection       = var.environment == "prod" ? true : false
  enable_http2                     = true
  enable_cross_zone_load_balancing = true
  subnets                          = var.alb_subnet_ids

  tags = {
    Name        = "${var.environment}-keycloak-alb"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ALB Target Group
# Note: Target group names are limited to 32 characters by AWS
resource "aws_lb_target_group" "keycloak" {
  name        = "${var.environment}-keycloak-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.main.id
  target_type = "ip"
  slow_start  = 120

  health_check {
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/health/ready"
    port                = 8080
    matcher             = "200-399"
  }

  tags = {
    Name        = "${var.environment}-keycloak-tg"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ALB Listener - HTTP (redirect to HTTPS if certificate is provided)
resource "aws_lb_listener" "keycloak_http_redirect" {
  count             = var.acm_certificate_arn != "" ? 1 : 0
  load_balancer_arn = aws_lb.keycloak.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

# ALB Listener - HTTP (forward to target group if no certificate)
resource "aws_lb_listener" "keycloak_http_forward" {
  count             = var.acm_certificate_arn == "" ? 1 : 0
  load_balancer_arn = aws_lb.keycloak.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.keycloak.arn
  }
}

# ALB Listener - HTTPS (only created if certificate is provided)
resource "aws_lb_listener" "keycloak_https" {
  count = var.acm_certificate_arn != "" ? 1 : 0

  load_balancer_arn = aws_lb.keycloak.arn
  port              = 443
  protocol          = "HTTPS"
  # NOTE: This policy only supports TLS 1.2 and 1.3 for improved security.
  # Older clients (e.g., those supporting only TLS 1.0/1.1) will not be able to connect.
  # If broader compatibility is required, consider using ELBSecurityPolicy-2016-08 instead.
  ssl_policy      = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn = var.acm_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.keycloak.arn
  }
}

# ECS Service
resource "aws_ecs_service" "keycloak" {
  name            = "${var.environment}-keycloak-service"
  cluster         = aws_ecs_cluster.keycloak.id
  task_definition = aws_ecs_task_definition.keycloak.arn
  desired_count   = var.ecs_desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets         = data.aws_subnets.keycloak.ids
    security_groups = [aws_security_group.ecs_tasks.id]
    # Set to false for private subnets with NAT Gateway
    # Set to true if using public subnets without NAT Gateway
    assign_public_ip = var.ecs_assign_public_ip
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.keycloak.arn
    container_name   = "keycloak"
    container_port   = 8080
  }

  # Grace period allows Keycloak startup time before health checks begin
  # Keycloak typically takes 30-60 seconds to fully initialize
  health_check_grace_period_seconds = 180

  depends_on = [
    aws_db_instance.keycloak,
    aws_lb_listener.keycloak_http_redirect,
    aws_lb_listener.keycloak_http_forward,
    aws_lb_listener.keycloak_https
  ]

  tags = {
    Name        = "${var.environment}-keycloak-service"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Auto Scaling Target for ECS Service
resource "aws_appautoscaling_target" "ecs_target" {
  max_capacity = var.ecs_max_capacity
  # Note: min_capacity is set to match desired_count
  # If you update desired_count, consider updating min_capacity accordingly
  min_capacity       = var.ecs_desired_count
  resource_id        = "service/${aws_ecs_cluster.keycloak.name}/${aws_ecs_service.keycloak.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Auto Scaling Policy - CPU
resource "aws_appautoscaling_policy" "ecs_policy_cpu" {
  name               = "${var.environment}-keycloak-cpu-autoscaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value = var.autoscaling_cpu_threshold
  }
}

# Auto Scaling Policy - Memory
resource "aws_appautoscaling_policy" "ecs_policy_memory" {
  name               = "${var.environment}-keycloak-memory-autoscaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }
    target_value = var.autoscaling_memory_threshold
  }
}
