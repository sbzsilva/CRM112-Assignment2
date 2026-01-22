terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# --- 1. Key Pair ---
# Generates a key for SSH access.
resource "tls_private_key" "pk" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "generated_key" {
  # Updated Name exactly as requested
  key_name   = "CRM112-Assignment2"
  public_key = tls_private_key.pk.public_key_openssh
}

resource "local_file" "pem_file" {
  content         = tls_private_key.pk.private_key_pem
  # Updated filename to match
  filename        = "${path.module}/CRM112-Assignment2.pem"
  file_permission = "0400"
}

# --- 2. Security Group ---
# [cite_start]Opens Ports 22, 9200, and 5601 as per assignment instructions [cite: 31-34].
resource "aws_security_group" "sg_elastic" {
  name        = "Elasticsearch-Kibana-SG"
  description = "Allow SSH, Elasticsearch, and Kibana"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "Elasticsearch API"
    from_port   = 9200
    to_port     = 9200
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "Kibana Dashboard"
    from_port   = 5601
    to_port     = 5601
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- 3. AMI Lookup (Amazon Linux 2023) ---
# [cite_start]Matches instructions to use Amazon Linux 2023[cite: 28].
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# --- 4. EC2 Instance ---
# [cite_start]Deploys t3.medium with 35GB Storage as requested[cite: 29, 35].
resource "aws_instance" "elastic_server" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = "t3.medium"
  key_name               = aws_key_pair.generated_key.key_name
  vpc_security_group_ids = [aws_security_group.sg_elastic.id]

  # Storage: 35GiB gp3 Root volume
  root_block_device {
    volume_size = 35
    volume_type = "gp3"
  }

  tags = { Name = "Elasticsearch + Kibana" }

  # --- USER DATA: Automates Part 2 & Part 3 of Assignment ---
  user_data = <<-EOF
    #!/bin/bash
    exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

    [cite_start]echo "--- Part 2: Install Prerequisites [cite: 40-42] ---"
    yum update -y
    yum install -y java-21-amazon-corretto-headless

    [cite_start]echo "--- Part 2: Install Elasticsearch [cite: 43-57] ---"
    rpm --import https://artifacts.elastic.co/GPG-KEY-elasticsearch
    
    cat <<EOT > /etc/yum.repos.d/elasticsearch.repo
    [elasticsearch]
    name=Elasticsearch repository for 8.x packages
    baseurl=https://artifacts.elastic.co/packages/8.x/yum
    gpgcheck=1
    gpgkey=https://artifacts.elastic.co/GPG-KEY-elasticsearch
    enabled=1
    autorefresh=1
    type=rpm-md
    EOT
    
    yum install -y elasticsearch

    [cite_start]echo "--- Part 2: Optimize Memory (Swap & Heap) [cite: 66-83] ---"
    # Create 2GB Swap file
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab

    # Configure Heap Size to 1GB
    mkdir -p /etc/elasticsearch/jvm.options.d/
    echo "-Xms1g" > /etc/elasticsearch/jvm.options.d/heap.options
    echo "-Xmx1g" >> /etc/elasticsearch/jvm.options.d/heap.options

    [cite_start]echo "--- Part 2: Install Kibana [cite: 88-89] ---"
    yum install -y kibana

    [cite_start]echo "--- Part 3: Disable Security (AUTOMATED) [cite: 100-137] ---"
    # The assignment asks to disable security. We will automate the config edits here.

    # 1. Configure Elasticsearch (Insecure Mode)
    cp /etc/elasticsearch/elasticsearch.yml /etc/elasticsearch/elasticsearch.yml.bak
    
    # We overwrite the config to match Part 3 requirements:
    # - Network Host: 0.0.0.0 (External Access)
    # - Security Enabled: false
    # - Discovery Type: single-node (prevents bootstrap checks failing)
    cat <<YML > /etc/elasticsearch/elasticsearch.yml
    path.data: /var/lib/elasticsearch
    path.logs: /var/log/elasticsearch
    network.host: 0.0.0.0
    http.port: 9200
    discovery.type: single-node
    xpack.security.enabled: false
    xpack.security.enrollment.enabled: false
    xpack.security.http.ssl.enabled: false
    xpack.security.transport.ssl.enabled: false
    YML

    # 2. Configure Kibana (Insecure Mode)
    cp /etc/kibana/kibana.yml /etc/kibana/kibana.yml.bak
    
    # We overwrite Kibana config to listen on 0.0.0.0 and use HTTP for Elastic
    cat <<YML > /etc/kibana/kibana.yml
    server.port: 5601
    server.host: "0.0.0.0"
    elasticsearch.hosts: ["http://localhost:9200"]
    YML

    echo "--- Start Services ---"
    systemctl daemon-reload
    systemctl enable --now elasticsearch
    systemctl enable --now kibana
  EOF
}

# --- 5. Outputs ---
output "SSH_Command" {
  value = "ssh -i CRM112-Assignment2.pem ec2-user@${aws_instance.elastic_server.public_ip}"
}

output "Elasticsearch_URL" {
  value = "http://${aws_instance.elastic_server.public_ip}:9200"
}

output "Kibana_URL" {
  value = "http://${aws_instance.elastic_server.public_ip}:5601"
}