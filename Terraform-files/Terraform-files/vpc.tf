provider "aws" {
  region = var.aws_region
}

# 1. VPC
resource "aws_vpc" "main-vpc-jee" {
  cidr_block           = var.vpc_cidr
  instance_tenancy     = "default"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "main-vpc-jee"
  }
}

# 2. Internet Gateway
resource "aws_internet_gateway" "IGW-jee" {
  vpc_id = aws_vpc.main-vpc-jee.id
  tags = {
    Name = "IGW-jee"
  }
}

# 3. Subnets
resource "aws_subnet" "public-subnet-jee" {
  vpc_id                  = aws_vpc.main-vpc-jee.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.az
  map_public_ip_on_launch = true

  tags = {
    Name = "public-subnet-jee"
  }
}

resource "aws_subnet" "private-subnet-jee" {
  vpc_id            = aws_vpc.main-vpc-jee.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = var.az

  tags = {
    Name = "private-subnet-jee"
  }
}

# 4. Route Tables & Associations
resource "aws_route_table" "publicRT-jee" {
  vpc_id = aws_vpc.main-vpc-jee.id
  tags   = { Name = "publicRT-jee" }
}

resource "aws_route_table" "privateRT-jee" {
  vpc_id = aws_vpc.main-vpc-jee.id
  tags   = { Name = "privateRT-jee" }
}

resource "aws_route_table_association" "publicAsso-jee" {
  subnet_id      = aws_subnet.public-subnet-jee.id
  route_table_id = aws_route_table.publicRT-jee.id
}

resource "aws_route_table_association" "privateAsso-jee" {
  subnet_id      = aws_subnet.private-subnet-jee.id
  route_table_id = aws_route_table.privateRT-jee.id
}

resource "aws_route" "public-route-jee" {
  route_table_id         = aws_route_table.publicRT-jee.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.IGW-jee.id
}

resource "aws_route" "private-route-jee" {
  route_table_id         = aws_route_table.privateRT-jee.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.NAT-jee.id
}

# 5. Elastic IP & NAT Gateway
resource "aws_eip" "EIP-jee" {
  domain = "vpc"
  tags   = { Name = "EIP-jee" }
}

resource "aws_nat_gateway" "NAT-jee" {
  availability_mode = "zonal"
  connectivity_type = "public"
  allocation_id     = aws_eip.EIP-jee.id
  subnet_id         = aws_subnet.public-subnet-jee.id
  tags              = { Name = "NAT-jee" }
  depends_on        = [aws_internet_gateway.IGW-jee]
}

# 6. Security Groups
resource "aws_security_group" "publicSG" {
  name        = "publicSG"
  description = "Allow SSH inbound traffic and all outbound traffic"
  vpc_id      = aws_vpc.main-vpc-jee.id
  tags        = { Name = "publicSG" }

  ingress {
    description = "SSH to public ec2"
    from_port   = 22
    to_port     = 22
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

resource "aws_security_group" "privateSG" {
  name        = "privateSG"
  description = "Allow SSH from publicSG and all outbound traffic"
  vpc_id      = aws_vpc.main-vpc-jee.id
  tags        = { Name = "privateSG" }

  ingress {
    description     = "SSH from public ec2"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.publicSG.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# 7. EC2 Instances
resource "aws_instance" "publicEC2-jee" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public-subnet-jee.id
  vpc_security_group_ids      = [aws_security_group.publicSG.id]
  associate_public_ip_address = true
  key_name                    = var.public_key_name

  tags = {
    Name = "publicEC2-jee"
  }
}

resource "aws_instance" "privateEC2-jee" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.private-subnet-jee.id
  vpc_security_group_ids      = [aws_security_group.privateSG.id]
  associate_public_ip_address = false
  key_name                    = var.private_key_name

  tags = {
    Name = "privateEC2-jee"
  }
}