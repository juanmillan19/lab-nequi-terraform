terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

# ---------- Red ----------
resource "aws_vpc" "lab" {
  cidr_block           = "10.60.0.0/16"
  enable_dns_hostnames = true
  tags = { Name = "lab-nequi-vpc" }
}

resource "aws_subnet" "a" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.60.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = true
  tags = { Name = "lab-nequi-subnet-a" }
}

resource "aws_subnet" "b" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.60.2.0/24"
  availability_zone       = "us-east-1b"
  map_public_ip_on_launch = true
  tags = { Name = "lab-nequi-subnet-b" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "lab-nequi-igw" }
}

resource "aws_route_table" "rt" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "lab-nequi-rt" }
}

resource "aws_route_table_association" "a" {
  subnet_id      = aws_subnet.a.id
  route_table_id = aws_route_table.rt.id
}

resource "aws_route_table_association" "b" {
  subnet_id      = aws_subnet.b.id
  route_table_id = aws_route_table.rt.id
}

# ---------- Grupos de seguridad ----------
resource "aws_security_group" "web" {
  name   = "lab-nequi-sg-web"
  vpc_id = aws_vpc.lab.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "lab-nequi-sg-web" }
}

resource "aws_security_group" "api" {
  name   = "lab-nequi-sg-api"
  vpc_id = aws_vpc.lab.id
  ingress {
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "lab-nequi-sg-api" }
}

resource "aws_security_group" "db" {
  name   = "lab-nequi-sg-db"
  vpc_id = aws_vpc.lab.id
  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.api.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "lab-nequi-sg-db" }
}

# ---------- Instancias ----------
resource "aws_instance" "db" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.a.id # zona us-east-1a
  vpc_security_group_ids = [aws_security_group.db.id]
  user_data              = file("scripts/db.sh")
  tags = { Name = "lab-nequi-db-az-a" }
}

resource "aws_instance" "api" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.b.id # zona us-east-1b
  vpc_security_group_ids = [aws_security_group.api.id]
  user_data              = templatefile("scripts/api.sh", { db_ip = aws_instance.db.private_ip })
  tags = { Name = "lab-nequi-api-az-b" }
}

resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.a.id # zona us-east-1a
  vpc_security_group_ids = [aws_security_group.web.id]
  user_data              = templatefile("scripts/web.sh", { api_ip = aws_instance.api.private_ip })
  tags = { Name = "lab-nequi-web-az-a" }
}

# ---------- Salidas ----------
output "db_private_ip"  { value = aws_instance.db.private_ip }
output "api_private_ip" { value = aws_instance.api.private_ip }
output "web_url"        { value = "http://${aws_instance.web.public_ip}" }
