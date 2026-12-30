terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region  = "eu-central-1"
  profile = "rahul-admin"
}


data "aws_ami" "linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

resource "aws_instance" "first_instance" {
  ami           = data.aws_ami.linux.id
  instance_type = "t3.micro"
  vpc_security_group_ids = [aws_security_group.first_instance.id]
  
  user_data_replace_on_change = true
  user_data = <<-EOF
    #!/bin/bash
    dnf install -y nginx
    echo "Hello from Terraform" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOF

  tags = {
    Name = "Hello World"
  }
}

resource "aws_security_group" "first_instance" {
  name = "learn-ec2-sg"
  description = "Http in everything out"
}

resource "aws_vpc_security_group_ingress_rule" "first_instance" {
  security_group_id = aws_security_group.first_instance.id
  cidr_ipv4 = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port =  80
  to_port = 80
}

resource "aws_vpc_security_group_egress_rule" "first_instance" {
  security_group_id = aws_security_group.first_instance.id
  cidr_ipv4 = "0.0.0.0/0"
  ip_protocol = "-1"
}


output "ami_id" {
  value = data.aws_ami.linux.id
}

output "public_ip" {
  value = aws_instance.first_instance.public_ip
}