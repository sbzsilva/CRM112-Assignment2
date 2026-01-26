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
resource "tls_private_key" "pk" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "generated_key" {
  key_name   = "CRM112-Assignment2"
  public_key = tls_private_key.pk.public_key_openssh
}

resource "local_file" "pem_file" {
  content         = tls_private_key.pk.private_key_pem
  filename        = "${path.module}/CRM112-Assignment2.pem"
  file_permission = "0400"
}

# --- 2. Security Group ---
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
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# --- 4. EC2 Instance ---
resource "aws_instance" "elastic_server" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = "t3.medium"
  key_name               = aws_key_pair.generated_key.key_name
  vpc_security_group_ids = [aws_security_group.sg_elastic.id]

  root_block_device {
    volume_size = 35
    volume_type = "gp3"
  }

  tags = { Name = "Elasticsearch + Kibana (Secure)" }

  # --- USER DATA: Install Only (No Security Disable) ---
  user_data = <<-EOF
    #!/bin/bash
    exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

    echo "--- 1. Install Prerequisites ---"
    yum update -y
    yum install -y java-21-amazon-corretto-headless

    echo "--- 2. Install Elasticsearch ---"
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

    echo "--- 3. Optimize Memory ---"
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab

    mkdir -p /etc/elasticsearch/jvm.options.d/
    echo "-Xms1g" > /etc/elasticsearch/jvm.options.d/heap.options
    echo "-Xmx1g" >> /etc/elasticsearch/jvm.options.d/heap.options

    echo "--- 4. Install Kibana ---"
    yum install -y kibana

    echo "--- 5. Configure External Access (Secure Mode) ---"
    # We MUST set server.host to 0.0.0.0 or you can't access the login page.
    # We do NOT touch security settings, so they remain ENABLED by default.
    echo 'server.host: "0.0.0.0"' | tee -a /etc/kibana/kibana.yml

    echo "--- 6. Start Services ---"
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
  value = "https://${aws_instance.elastic_server.public_ip}:9200"
}

output "Kibana_URL" {
  value = "http://${aws_instance.elastic_server.public_ip}:5601"
}

output "NEXT_STEPS" {
  value = "Run 'sudo /usr/share/elasticsearch/bin/elasticsearch-reset-password -u elastic' and 'sudo /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token -s kibana' inside the server to get login credentials."
}