############################
##       SigNoz           ##
############################

# SigNoz Monitoring Infrastructure
# Resources for SigNoz observability platform

locals {
  env = var.environment != null ? var.environment : "qa"
}

data "aws_subnet" "qa_instance_subnet" {
  id = "subnet-0178715868c6eb836"
}

############################
## EC2 Instance           ##
############################

resource "aws_instance" "signoz_qa" {
  ami                         = "ami-0a65aa8e8ce6b9fa8"
  instance_type               = "t3.medium"
  key_name                    = var.key_name
  subnet_id                   = "subnet-0178715868c6eb836"
  vpc_security_group_ids      = [aws_security_group.signoz_sg_qa.id]
  iam_instance_profile        = aws_iam_instance_profile.signoz_ssm_profile.name
  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    set -e

    # Logging function
    log() { echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*" | tee -a /var/log/signoz-setup.log; }

    log "Starting SigNoz setup..."
    yum update -y || true

    # Clean up any stale Docker CE repo (404s on AL2) and yum caches
    log "Removing docker-ce repo if present..."
    rm -f /etc/yum.repos.d/docker-ce.repo
    yum-config-manager --disable docker-ce-stable || true
    yum clean all
    rm -rf /var/cache/yum

    # Install Docker from Amazon Linux extras (known-good on AL2)
    log "Installing Docker via amazon-linux-extras..."
    amazon-linux-extras install docker -y || yum install -y docker
    systemctl enable docker
    systemctl start docker
    usermod -aG docker ec2-user || true

    log "Docker version:"
    docker --version >> /var/log/signoz-setup.log 2>&1 || true

    # Install docker-compose via pip (fallback path, repo-free)
    log "Installing python3-pip and docker-compose via pip (system-wide)..."
    yum install -y python3-pip
    pip3 install --upgrade pip
    pip3 install --no-cache-dir docker-compose
    # Ensure docker-compose is on PATH for both root and ec2-user
    ln -sf /usr/local/bin/docker-compose /usr/bin/docker-compose
    chown root:root /usr/local/bin/docker-compose || true
    chmod 755 /usr/local/bin/docker-compose || true
    docker-compose --version >> /var/log/signoz-setup.log 2>&1 || true
    log "docker-compose installed and linked into /usr/bin"

    # Download SigNoz Compose
    mkdir -p /opt/signoz
    mkdir -p /opt/common/clickhouse

    # Ensure config.xml, users.xml, and cluster.xml exist as FILES (not directories)
    # Docker will create them as directories if they don't exist, so we must pre-create them

    # Remove if they exist as directories
    [ -d /opt/common/clickhouse/config.xml ] && rm -rf /opt/common/clickhouse/config.xml
    [ -d /opt/common/clickhouse/users.xml ] && rm -rf /opt/common/clickhouse/users.xml
    [ -d /opt/common/clickhouse/cluster.xml ] && rm -rf /opt/common/clickhouse/cluster.xml

    # Create minimal valid ClickHouse config.xml as a file
    cat > /opt/common/clickhouse/config.xml <<'XMLEOF'
<?xml version="1.0"?>
<clickhouse>
    <logger>
        <level>information</level>
        <log>/var/log/clickhouse-server/clickhouse-server.log</log>
        <errorlog>/var/log/clickhouse-server/clickhouse-server.err.log</errorlog>
    </logger>
    <http_port>8123</http_port>
    <tcp_port>9000</tcp_port>
    <mysql_port>3306</mysql_port>
    <path>/var/lib/clickhouse</path>
    <tmp_path>/var/lib/clickhouse/tmp</tmp_path>
    <user_files_path>/var/lib/clickhouse/user_files</user_files_path>
    <format_schema_path>/var/lib/clickhouse/format_schemas</format_schema_path>
    <user_directories>
        <users_xml>
            <path>users.xml</path>
        </users_xml>
    </user_directories>
    <default_profile>default</default_profile>
    <remote_servers>
        <cluster>
            <shard>
                <replica>
                    <host>localhost</host>
                    <port>9000</port>
                </replica>
            </shard>
        </cluster>
    </remote_servers>
</clickhouse>
XMLEOF

    # Verify it's a regular file, not a directory
    if [ ! -f /opt/common/clickhouse/config.xml ]; then
      log "ERROR: config.xml is not a regular file"
      exit 1
    fi
    chmod 644 /opt/common/clickhouse/config.xml
    log "config.xml created as regular file"

    # Create users.xml as a file
    cat > /opt/common/clickhouse/users.xml <<'XMLEOF'
<?xml version="1.0"?>
<clickhouse>
    <profiles>
        <default>
            <max_memory_usage>10000000000</max_memory_usage>
            <use_uncompressed_cache>0</use_uncompressed_cache>
            <load_balancing>random</load_balancing>
        </default>
    </profiles>
    <users>
        <default>
            <password></password>
            <networks>
                <ip>::/0</ip>
            </networks>
            <profile>default</profile>
            <quota>default</quota>
        </default>
    </users>
    <quotas>
        <default>
            <interval>
                <duration>3600</duration>
                <queries>0</queries>
                <errors>0</errors>
                <result_rows>0</result_rows>
                <read_rows>0</read_rows>
                <execution_time>0</execution_time>
            </interval>
        </default>
    </quotas>
</clickhouse>
XMLEOF

    # Verify it's a regular file, not a directory
    if [ ! -f /opt/common/clickhouse/users.xml ]; then
      log "ERROR: users.xml is not a regular file"
      exit 1
    fi
    chmod 644 /opt/common/clickhouse/users.xml
    log "users.xml created as regular file"

    # Create cluster.xml as a file (for SigNoz distributed queries)
    cat > /opt/common/clickhouse/cluster.xml <<'XMLEOF'
<?xml version="1.0"?>
<clickhouse>
    <clusters>
        <cluster>
            <shard>
                <replica>
                    <host>localhost</host>
                    <port>9000</port>
                </replica>
            </shard>
        </cluster>
    </clusters>
</clickhouse>
XMLEOF

    # Verify it's a regular file, not a directory
    if [ ! -f /opt/common/clickhouse/cluster.xml ]; then
      log "ERROR: cluster.xml is not a regular file"
      exit 1
    fi
    chmod 644 /opt/common/clickhouse/cluster.xml
    log "cluster.xml created as regular file"

    cd /opt/signoz
    log "Downloading SigNoz docker-compose.yaml..."
    curl -fsSL "https://raw.githubusercontent.com/SigNoz/signoz/main/deploy/docker/docker-compose.yaml" -o docker-compose.yaml

    if [ ! -f docker-compose.yaml ]; then
      log "ERROR: docker-compose.yaml not found"
      exit 1
    fi
    log "docker-compose.yaml downloaded successfully"

    # Pull images
    log "Pulling Docker images (this may take several minutes)..."
    docker-compose pull >> /var/log/signoz-setup.log 2>&1 || {
      log "WARNING: Image pull had warnings, continuing..."
    }
    log "Images pulled"

    # Start services
    log "Starting SigNoz services..."
    docker-compose up -d >> /var/log/signoz-setup.log 2>&1
    log "SigNoz services started"

    # Wait for stabilization
    log "Waiting 60 seconds for services to stabilize..."
    sleep 60

    # Show final status
    log "Final container status:"
    docker ps -a >> /var/log/signoz-setup.log 2>&1
    log "Setup complete! Check service status with: docker-compose ps"
  EOF

  tags = {
    Name        = "SigNoz_QA"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## IAM for SSM            ##
############################

resource "aws_iam_role" "signoz_ssm_role" {
  name = "signoz-qa-ssm-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect    = "Allow",
      Principal = { Service = "ec2.amazonaws.com" },
      Action    = "sts:AssumeRole"
    }]
  })

  tags = {
    Name        = "signoz-qa-ssm-role"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role_policy_attachment" "signoz_ssm_core" {
  role       = aws_iam_role.signoz_ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "signoz_ssm_profile" {
  name = "signoz-qa-ssm-profile"
  role = aws_iam_role.signoz_ssm_role.name
}

############################
## Security Groups        ##
############################

resource "aws_security_group" "signoz_sg_qa" {
  name        = "SigNoz_SG_qa"
  description = "allow access to sigNoz"
  vpc_id      = "vpc-09cd8663c2b84b41f"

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
    Name        = "SigNoz_SG_qa"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## Load Balancer          ##
############################

resource "aws_lb" "signoz_alb_qa" {
  name               = "SigNoz-alb-qa"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.signoz_sg_qa.id]
  subnets            = ["subnet-0178715868c6eb836", "subnet-02f989d1852fb8d6e"]

  tags = {
    Name        = "SigNoz-alb-qa"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

############################
## Target Groups          ##
############################

resource "aws_lb_target_group" "signoz_tg" {
  name_prefix = "SNTG-"
  port        = 3301
  protocol    = "HTTP"
  vpc_id      = "vpc-09cd8663c2b84b41f"

  health_check {
    enabled             = true
    interval            = 30
    path                = "/api/v1/status"
    port                = 8080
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

  lifecycle {
    create_before_destroy = true
  }
}

############################
## EBS Volumes            ##
############################

resource "aws_ebs_volume" "signoz_qa_volume" {
  availability_zone = data.aws_subnet.qa_instance_subnet.availability_zone
  size              = 20
  type              = "gp3"
  iops              = 3000
  throughput        = 125

  tags = {
    Name        = "SigNoz-QA-Volume"
    Environment = local.env
    ManagedBy   = "terraform"
  }
}

resource "aws_volume_attachment" "signoz_qa_volume_attachment" {
  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.signoz_qa_volume.id
  instance_id = aws_instance.signoz_qa.id
}

############################
## Target Group Attachment ##
############################

resource "aws_lb_target_group_attachment" "signoz_instance" {
  target_group_arn = aws_lb_target_group.signoz_tg.arn
  target_id        = aws_instance.signoz_qa.id
  port             = 3301
}

resource "aws_lb_listener" "signoz_http" {
  load_balancer_arn = aws_lb.signoz_alb_qa.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.signoz_tg.arn
  }
}

# HTTPS listener commented out - add certificate_arn when QA cert is available
# resource "aws_lb_listener" "signoz_https" {
#   load_balancer_arn = aws_lb.signoz_alb_qa.arn
#   port              = 443
#   protocol          = "HTTPS"
#   ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
#   certificate_arn   = "arn:aws:acm:us-west-1:529088256236:certificate/YOUR_QA_CERT_ARN"
#
#   default_action {
#     type             = "forward"
#     target_group_arn = aws_lb_target_group.signoz_tg.arn
#   }
# }
