############################
##       SigNoz           ##
############################

# SigNoz Monitoring Infrastructure
# Resources for SigNoz observability platform

locals {
  env = var.environment != null ? var.environment : "dev"
}

############################
## EC2 Instance           ##
############################

resource "aws_instance" "signoz_dev" {
  ami                    = "ami-04f167a56786e4b09"
  instance_type          = "t3.medium"
  key_name               = "SigNoz_Dev"
  subnet_id              = "subnet-0ff07c954589048e5"
  vpc_security_group_ids = ["sg-098b2c9966dfd4ed8"]
  iam_instance_profile   = "cloudwatch_access"

  tags = {
    Name        = "SigNoz_Dev"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## Security Groups        ##
############################

resource "aws_security_group" "signoz_sg_dev" {
  name        = "SigNoz_SG_dev"
  description = "allow access to sigNoz"
  vpc_id      = "vpc-00c06bd76378f5310"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8888
    to_port     = 8888
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 4318
    to_port     = 4318
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 4317
    to_port     = 4317
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "SigNoz_SG_dev"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## Load Balancer          ##
############################

resource "aws_lb" "signoz_alb_dev" {
  name               = "SigNoz-alb-dev"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.signoz_sg_dev.id]
  subnets            = ["subnet-08a5ce70db6a55be0", "subnet-0990c97df0b8b176c", "subnet-0ff07c954589048e5"]

  tags = {
    Name        = "SigNoz-alb-dev"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## Target Groups          ##
############################

resource "aws_lb_target_group" "signoz_tg" {
  name     = "SigNoz-TG"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = "vpc-00c06bd76378f5310"

  health_check {
    enabled             = true
    interval            = 30
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    healthy_threshold   = 5
    unhealthy_threshold = 2
    matcher             = "200"
  }

  tags = {
    Name        = "SigNoz-TG"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## EBS Volumes            ##
############################

resource "aws_ebs_volume" "signoz_dev_volume" {
  availability_zone = "us-east-2b"
  size              = 20
  type              = "gp3"
  iops              = 3000
  throughput        = 125

  tags = {
    Name        = "SigNoz-Dev-Volume"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

resource "aws_volume_attachment" "signoz_dev_volume_attachment" {
  device_name = "/dev/sda1"
  volume_id   = aws_ebs_volume.signoz_dev_volume.id
  instance_id = aws_instance.signoz_dev.id
}

resource "aws_lb_listener" "signoz_http" {
  load_balancer_arn = aws_lb.signoz_alb_dev.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.signoz_tg.arn
  }
}

resource "aws_lb_listener" "signoz_https" {
  load_balancer_arn = aws_lb.signoz_alb_dev.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = "arn:aws:acm:us-east-2:529088256236:certificate/35cf2de8-2ddb-4ac8-99bb-99250d7d6890"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.signoz_tg.arn
  }
}
