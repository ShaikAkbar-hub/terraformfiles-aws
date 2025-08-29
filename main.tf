provider "aws" {
  region = var.region
  access_key = var.access_key
  secret_key = var.secret_key
}


resource "aws_vpc" "my-vpc" {
  cidr_block = var.vpc_cidr
  tags = {
    Name= "my-vpc"
  }
}
resource "aws_subnet" "public-subnet" {
  vpc_id = "${aws_vpc.my-vpc.id}"
  cidr_block = var.public_subnet_cidr
  map_public_ip_on_launch = var.public_ip
  tags = {
    Name= "public-subnet"
  }
}
resource "aws_subnet" "private-subnet" {
  vpc_id = "${aws_vpc.my-vpc.id}"
  cidr_block = var.private_subnet_cidr
  tags = {
    Name= "private-subnet"
  }
}
resource "aws_internet_gateway" "internet-gateway" {
  vpc_id = "${aws_vpc.my-vpc.id}"
  tags = {
    Name= "internet-gateway"
  }
}
resource "aws_route_table" "my-routetable" {
  vpc_id = "${aws_vpc.my-vpc.id}"
  tags = {
    Name= "my-routetable"
  }
}
resource "aws_route_table_association" "routetableassociation" {
  route_table_id = aws_route_table.my-routetable.id
  subnet_id = aws_subnet.public-subnet.id
}
resource "aws_route" "route-rules" {
  route_table_id = aws_route_table.my-routetable.id
  destination_cidr_block = var.all_traffic
  gateway_id = aws_internet_gateway.internet-gateway.id
}
resource "aws_security_group" "first-security-group" {
  name = var.security_group_name
  vpc_id = aws_vpc.my-vpc.id
  ingress {
    from_port = var.port
    to_port = var.port
    protocol = var.protocol
    cidr_blocks = [var.all_traffic]
  }
  egress {
    from_port = var.port
    to_port = var.port
    protocol = var.protocol
    cidr_blocks = [var.all_traffic]
  }
  tags = {
    Name= "first-security-group"
  }
}
resource "aws_instance" "my-instance" {
  ami = var.ami
  region = var.instance_region
  instance_type = var.instance_type
  key_name = var.key_name
  tags = {
    Name= "my-instance"
  }
  subnet_id = aws_subnet.public-subnet.id
  associate_public_ip_address = var.associate_public_ip_address
  vpc_security_group_ids = [aws_security_group.first-security-group.id]
  user_data = <<-EOF
      #!/bin/bash
      apt-get update
      apt-get install -y tomcat10
      apt-get install -y apache2
      systemctl start apache2
      systemctl enable apache2
      EOF
}
resource "aws_ami_from_instance" "tomcat-apache2" {
  name               = "tomcat-apache2"
  source_instance_id = aws_instance.my-instance.id
}
resource "aws_launch_template" "mytemplate" {
  image_id = aws_ami_from_instance.tomcat-apache2.id
  instance_type = var.instance_type
  vpc_security_group_ids = [aws_security_group.first-security-group.id]
}
resource "aws_autoscaling_group" "mygroup" {
  max_size = 3
  min_size = 2
  desired_capacity = 2
  vpc_zone_identifier = [aws_subnet.public-subnet.id]
  launch_template {
    id = aws_launch_template.mytemplate.id
    version = "$Latest"
  }
}
