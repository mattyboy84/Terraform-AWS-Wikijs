terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    time = {
      source = "hashicorp/time"
    }
    # https://registry.terraform.io/providers/kreuzwerker/docker/latest/docs/resources/image
    docker = {
      source = "kreuzwerker/docker"
    }
  }
}

# The attribute `${data.aws_caller_identity.this.account_id}` will be current account number.
# data "aws_caller_identity" "this" {}

# The attribute `${data.aws_region.this.region}` will be current region
data "aws_region" "this" {}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ecr_authorization_token" "container_registry_token" {}

locals {
  regional_rds_secret_arn = replace(var.rds_secret_arn, split(":", var.rds_secret_arn)[3], var.region)
}

resource "aws_iam_role" "lambda_database_role" {
  count = var.primary ? 1 : 0

  name = "${var.baseName}-${var.region}-lambda_database_role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole"
        ]
        Effect = "Allow"
        Principal = {
          Service = ["lambda.amazonaws.com"]
        }
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lambda_database_role"
    },
    var.tags
  )
}

resource "aws_iam_policy" "lambda_database_role_policy" {
  count = var.primary ? 1 : 0

  name = "${var.baseName}-${var.region}-lambda_database_role_policy"
  path = "/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Effect = "Allow"
        Resource = "*"
      },
      {
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Effect = "Allow"
        Resource = local.regional_rds_secret_arn
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lambda_database_role_policy"
    },
    var.tags
  )
}

resource "aws_iam_role_policy_attachment" "lambda_database_role_policy_attachment" {
  count = var.primary ? 1 : 0

  policy_arn = aws_iam_policy.lambda_database_role_policy[0].arn
  role = aws_iam_role.lambda_database_role[0].name
}

resource "aws_iam_role_policy_attachment" "lambda_database_role_AWSLambdaVPCAccessExecutionRole" {
  count = var.primary ? 1 : 0
  
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
  role = aws_iam_role.lambda_database_role[0].name
}

resource "aws_iam_role" "lambda_database_certificate_role" {
  name = "${var.baseName}-${var.region}-lambda_database_certificate_role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole"
        ]
        Effect = "Allow"
        Principal = {
          Service = ["lambda.amazonaws.com"]
        }
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lambda_database_certificate_role"
    },
    var.tags
  )
}

resource "aws_iam_policy" "lambda_database_certificate_role_policy" {
  name = "${var.baseName}-${var.region}-lambda_database_certificate_role_policy"
  path = "/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Effect = "Allow"
        Resource = "*"
      }
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lambda_database_certificate_role_policy"
    },
    var.tags
  )
}

resource "aws_iam_role_policy_attachment" "lambda_database_certificate_role_policy_attachment" {
  policy_arn = aws_iam_policy.lambda_database_certificate_role_policy.arn
  role = aws_iam_role.lambda_database_certificate_role.name
}

resource "aws_iam_role" "monitoring-role" {
  name = "${var.baseName}-${var.region}-monitoring-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole"
        ]
        Effect = "Allow"
        Principal = {
          Service = ["rds.amazonaws.com", "monitoring.rds.amazonaws.com"]
        }
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-monitoring-role"
    },
    var.tags
  )
}

resource "aws_iam_role_policy_attachment" "monitoring-role_CloudWatchFullAccess" {
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchFullAccess"
  role = aws_iam_role.monitoring-role.name
}

resource "aws_iam_role" "ec2-role" {
  name = "${var.baseName}-${var.region}-ec2-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole"
        ]
        Effect = "Allow"
        Principal = {
          Service = ["ec2.amazonaws.com", "ssm.amazonaws.com"]
        }
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ec2-role"
    },
    var.tags
  )
}

resource "aws_iam_role_policy" "secrets_policy" {
  name = "${var.baseName}-${var.region}-secrets-policy"
  role = aws_iam_role.ec2-role.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = local.regional_rds_secret_arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ec2-role_CloudWatchAgentServerPolicy" {
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  role = aws_iam_role.ec2-role.name
}

resource "aws_iam_role_policy_attachment" "ec2-role_AmazonSSMManagedInstanceCore" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  role = aws_iam_role.ec2-role.name
}

# Role used by the container to make AWS API calls on the user's behalf
resource "aws_iam_role" "ECSTaskExecutionRole" {
  name = "${var.baseName}-${var.region}-ECSTaskExecutionRole"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole"
        ]
        Effect = "Allow"
        Principal = {
          Service = ["ecs-tasks.amazonaws.com"]
        }
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ECSTaskExecutionRole"
    },
    var.tags
  )
}

resource "aws_iam_policy" "ECSTaskExecutionRole_policy" {
  name = "${var.baseName}-${var.region}-ECSTaskExecutionRole_policy"
  path = "/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:getCallerIdentity"
        ]
        Effect = "Allow"
        Resource = "*"
      },
      {
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Effect = "Allow"
        Resource = local.regional_rds_secret_arn
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ECSTaskExecutionRole_policy"
    },
    var.tags
  )
}

resource "aws_iam_role_policy_attachment" "ECSTaskExecutionRole_policy_attachment" {

  policy_arn = aws_iam_policy.ECSTaskExecutionRole_policy.arn
  role = aws_iam_role.ECSTaskExecutionRole.name
}

resource "aws_iam_role_policy_attachment" "ECSTaskExecutionRole_AmazonECSTaskExecutionRolePolicy" {
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
  role = aws_iam_role.ECSTaskExecutionRole.name
}

# Role that allows containers in the make to make API requests to AWS Services
resource "aws_iam_role" "ECSTaskRole" {
  name = "${var.baseName}-${var.region}-ECSTaskRole"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole"
        ]
        Effect = "Allow"
        Principal = {
          Service = ["ecs-tasks.amazonaws.com"]
        }
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ECSTaskRole"
    },
    var.tags
  )
}

resource "aws_iam_policy" "ECSTaskRole_policy" {
  name = "${var.baseName}-${var.region}-ECSTaskRole_policy"
  path = "/"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:getCallerIdentity"
        ]
        Effect = "Allow"
        Resource = "*"
      },
      {
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Effect = "Allow"
        Resource = local.regional_rds_secret_arn
      },
    ]
  })

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ECSTaskRole_policy"
    },
    var.tags
  )
}

resource "aws_iam_role_policy_attachment" "ECSTaskRole_policy_attachment" {
  policy_arn = aws_iam_policy.ECSTaskRole_policy.arn
  role = aws_iam_role.ECSTaskRole.name
}

resource "aws_iam_role_policy_attachment" "ECSTaskRole_AmazonECSTaskExecutionRolePolicy" {
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
  role = aws_iam_role.ECSTaskRole.name
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.baseName}-${var.region}-ec2-profile"
  role = aws_iam_role.ec2-role.name

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ec2-profile"
    },
    var.tags
  )
}

resource "aws_vpc" "vpc" {
  cidr_block = var.vpcCIDR
  enable_dns_hostnames = true
  enable_dns_support = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-vpc"
    },
    var.tags
  )
}

resource "aws_eip" "eipA" {
  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-eipA"
    },
    var.tags
  )
}

resource "aws_eip" "eipB" {
  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-eipB"
    },
    var.tags
  )
}

resource "aws_eip" "eipC" {
  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-eipC"
    },
    var.tags
  )
}

resource "aws_nat_gateway" "natA" {
  allocation_id = aws_eip.eipA.id
  subnet_id = aws_subnet.publicSubnetA.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-natA"
    },
    var.tags
  )
  depends_on = [ aws_internet_gateway.internetGateway ]
}

resource "aws_nat_gateway" "natB" {
  allocation_id = aws_eip.eipB.id
  subnet_id = aws_subnet.publicSubnetB.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-natB"
    },
    var.tags
  )
  depends_on = [ aws_internet_gateway.internetGateway ]
}

resource "aws_nat_gateway" "natC" {
  allocation_id = aws_eip.eipC.id
  subnet_id = aws_subnet.publicSubnetC.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-natC"
    },
    var.tags
  )
  depends_on = [ aws_internet_gateway.internetGateway ]
}

resource "aws_subnet" "publicSubnetA" {
  vpc_id = aws_vpc.vpc.id
  cidr_block = cidrsubnet(var.vpcCIDR, 8, 0)
  map_public_ip_on_launch = true
  availability_zone = "${var.region}a"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-publicSubnetA"
    },
    var.tags
  )
}

resource "aws_route_table_association" "publicSubnetAAssociation" {
  subnet_id = aws_subnet.publicSubnetA.id
  route_table_id = aws_route_table.publicRouteTable.id
}

resource "aws_subnet" "publicSubnetB" {
  vpc_id = aws_vpc.vpc.id
  cidr_block = cidrsubnet(var.vpcCIDR, 8, 1)
  map_public_ip_on_launch = true
  availability_zone = "${var.region}b"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-publicSubnetB"
    },
    var.tags
  )
}

resource "aws_route_table_association" "publicSubnetBAssociation" {
  subnet_id = aws_subnet.publicSubnetB.id
  route_table_id = aws_route_table.publicRouteTable.id
}

resource "aws_subnet" "publicSubnetC" {
  vpc_id = aws_vpc.vpc.id
  cidr_block = cidrsubnet(var.vpcCIDR, 8, 2)
  map_public_ip_on_launch = true
  availability_zone = "${var.region}c"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-publicSubnetC"
    },
    var.tags
  )
}

resource "aws_route_table_association" "publicSubnetCAssociation" {
  subnet_id = aws_subnet.publicSubnetC.id
  route_table_id = aws_route_table.publicRouteTable.id
}

resource "aws_subnet" "privateSubnetA" {
  vpc_id = aws_vpc.vpc.id
  cidr_block = cidrsubnet(var.vpcCIDR, 8, 3)
  map_public_ip_on_launch = false
  availability_zone = "${var.region}a"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-privateSubnetA"
    },
    var.tags
  )
}

resource "aws_route_table_association" "privateSubnetAAssociation" {
  subnet_id = aws_subnet.privateSubnetA.id
  route_table_id = aws_route_table.privateRouteTableA.id
}

resource "aws_subnet" "privateSubnetB" {
  vpc_id = aws_vpc.vpc.id
  cidr_block = cidrsubnet(var.vpcCIDR, 8, 4)
  map_public_ip_on_launch = false
  availability_zone = "${var.region}b"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-privateSubnetB"
    },
    var.tags
  )
}

resource "aws_route_table_association" "privateSubnetBAssociation" {
  subnet_id = aws_subnet.privateSubnetB.id
  route_table_id = aws_route_table.privateRouteTableB.id
}

resource "aws_subnet" "privateSubnetC" {
  vpc_id = aws_vpc.vpc.id
  cidr_block = cidrsubnet(var.vpcCIDR, 8, 5)
  map_public_ip_on_launch = false
  availability_zone = "${var.region}c"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-privateSubnetC"
    },
    var.tags
  )
}

resource "aws_route_table_association" "privateSubnetCAssociation" {
  subnet_id = aws_subnet.privateSubnetC.id
  route_table_id = aws_route_table.privateRouteTableC.id
}


resource "aws_route_table" "publicRouteTable" {
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-publicRouteTable"
    },
    var.tags
  )
}

resource "aws_route_table" "privateRouteTableA" {
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-privateRouteTableA"
    },
    var.tags
  )
}

resource "aws_route_table" "privateRouteTableB" {
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-privateRouteTableB"
    },
    var.tags
  )
}

resource "aws_route_table" "privateRouteTableC" {
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-privateRouteTableC"
    },
    var.tags
  )
}

resource "aws_route" "natRouteA" {
  route_table_id = aws_route_table.privateRouteTableA.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id = aws_nat_gateway.natA.id
}

resource "aws_route" "natRouteB" {
  route_table_id = aws_route_table.privateRouteTableB.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id = aws_nat_gateway.natB.id
}

resource "aws_route" "natRouteC" {
  route_table_id = aws_route_table.privateRouteTableC.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id = aws_nat_gateway.natC.id
}

# creates and associates the IGW. skips the "aws_internet_gateway_attachment" resource
resource "aws_internet_gateway" "internetGateway" {
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-internetGateway"
    },
    var.tags
  )
}

resource "aws_route" "igw_route" {
  route_table_id = aws_route_table.publicRouteTable.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id = aws_internet_gateway.internetGateway.id
}

resource "aws_security_group" "clusterSecurityGroup" {
  name = "security group"
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-clusterSecurityGroup"
    },
    var.tags
  )
}

resource "aws_security_group_rule" "ingress" {
  type = "ingress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.clusterSecurityGroup.id
  cidr_blocks = [ var.vpcCIDR ]
}

resource "aws_security_group_rule" "egress" {
  type = "egress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.clusterSecurityGroup.id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_security_group" "vpcEndpointsecurityGroup" {
  name = "endpoint security group"
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-vpcEndpointsecurityGroup"
    },
    var.tags
  )
}

resource "aws_security_group_rule" "vpce-ingress" {
  type = "ingress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.vpcEndpointsecurityGroup.id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_security_group_rule" "vpce-egress" {
  type = "egress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.vpcEndpointsecurityGroup.id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_security_group" "ecsSecurityGroup" {
  name = "ecs security group"
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecsSecurityGroup"
    },
    var.tags
  )
}

resource "aws_security_group_rule" "ecsSecurityGroup-ingress-lb" {
  type = "ingress"
  from_port = "3000"
  to_port = "3000"
  protocol = "tcp"
  security_group_id = aws_security_group.ecsSecurityGroup.id
  source_security_group_id = aws_security_group.loadBalancerSecurityGroup.id
}

resource "aws_security_group_rule" "ecsSecurityGroup-egress" {
  type = "egress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.ecsSecurityGroup.id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_security_group" "loadBalancerSecurityGroup" {
  name = "load balancer security group"
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-loadBalancerSecurityGroup"
    },
    var.tags
  )
}

resource "aws_security_group_rule" "loadBalancerSecurityGroup-ingress-https" {
  type = "ingress"
  from_port = "443"
  to_port = "443"
  protocol = "tcp"
  security_group_id = aws_security_group.loadBalancerSecurityGroup.id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_security_group_rule" "loadBalancerSecurityGroup-egress" {
  type = "egress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.loadBalancerSecurityGroup.id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_security_group" "lambdaSecurityGroup" {
  count = var.primary ? 1 : 0

  name = "lambda security group"
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lambdaSecurityGroup"
    },
    var.tags
  )
}

resource "aws_security_group_rule" "lambdaSecurityGroup-egress" {
  count = var.primary ? 1 : 0

  type = "egress"
  from_port = "-1"
  to_port = "-1"
  protocol = "-1"
  security_group_id = aws_security_group.lambdaSecurityGroup[0].id
  cidr_blocks = [ "0.0.0.0/0" ]
}

resource "aws_vpc_endpoint" "sts" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.sts"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-sts"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "ecr_dkr" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.ecr.dkr"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecr.dkr"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "ecr_api" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.ecr.api"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecr.api"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "ecs" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.ecs"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecs"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "ecs_agent" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.ecs-agent"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecs-agent"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "ecs_telemetry" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.ecs-telemetry"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecs-telemetry"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "xray" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.xray"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-xray"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "logs" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.logs"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-logs"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "secretsmanager" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Interface"
  service_name = "com.amazonaws.${var.region}.secretsmanager"
  subnet_ids = sort([ aws_subnet.privateSubnetA.id, aws_subnet.privateSubnetB.id, aws_subnet.privateSubnetC.id ])
  security_group_ids = [ aws_security_group.vpcEndpointsecurityGroup.id ]
  private_dns_enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-secretsmanager"
    },
    var.tags
  )
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id = aws_vpc.vpc.id
  vpc_endpoint_type = "Gateway"
  service_name = "com.amazonaws.${var.region}.s3"
  route_table_ids = [
    aws_route_table.privateRouteTableA.id,
    aws_route_table.privateRouteTableB.id,
    aws_route_table.privateRouteTableC.id
  ]

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-s3"
    },
    var.tags
  )
}

resource "aws_db_subnet_group" "subnetGroup" {
  name = "name"
  subnet_ids = sort([
    aws_subnet.privateSubnetA.id,
    aws_subnet.privateSubnetB.id,
    aws_subnet.privateSubnetC.id
  ])

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-subnetGroup"
    },
    var.tags
  )
}

# Don't create a KMS Key replica if we're deploying to the primary region.
resource "aws_kms_replica_key" "kmsKeyReplica" {
  count = var.primary ? 0 : 1
  primary_key_arn = var.kms_key_arn
  description = "Multi-Region replica key"
  deletion_window_in_days = 7
  enabled = true

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-kmsKeyReplica"
    },
    var.tags
  )
}

# Don't create a KMS Key replica policy if we're deploying to the primary region.
resource "aws_kms_key_policy" "kmsKeyReplicaPolicy" {
  count = var.primary ? 0 : 1
  key_id = aws_kms_replica_key.kmsKeyReplica[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "key-default-1"
    Statement = [
      {
        Sid = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.accountId}:root"
        },
        Action = "kms:*"
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_alias" "kmsKeyAlias" {
  name = "alias/${var.baseName}-alias"
  target_key_id = var.primary ? var.kms_key_id : aws_kms_replica_key.kmsKeyReplica[0].id
}

resource "aws_rds_cluster" "cluster" {
  cluster_identifier = "${var.baseName}-${var.region}-cluster"
  engine = var.global_cluster_engine
  engine_mode = "provisioned"
  engine_version = var.global_cluster_engine_version
  storage_type = "aurora-iopt1"
  master_username = var.primary ? var.rds_username : null
  master_password = var.primary ? var.rds_password : null
  enable_global_write_forwarding = var.primary ? null : true
  db_subnet_group_name = aws_db_subnet_group.subnetGroup.name
  vpc_security_group_ids = [ aws_security_group.clusterSecurityGroup.id ]
  copy_tags_to_snapshot = true
  #database_insights_mode = "advanced"
  enable_http_endpoint = true
  enable_local_write_forwarding = false # If the reader nodes are allowed to forward writes to the write node.
  port = var.databasePort
  db_cluster_parameter_group_name = "default.aurora-postgresql17"
  skip_final_snapshot = true
  storage_encrypted = true
  kms_key_id = var.primary ? var.kms_key_arn : aws_kms_replica_key.kmsKeyReplica[0].arn

  global_cluster_identifier = var.global_cluster_identifier

  serverlessv2_scaling_configuration {
    max_capacity = 1.0
    min_capacity = 0.0
    seconds_until_auto_pause = 3600
  }

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-cluster"
    },
    var.tags
  )

  lifecycle {
    ignore_changes = [ replication_source_identifier ]
  }
}

resource "aws_rds_cluster_instance" "instance" {
  identifier = "${var.baseName}-${var.region}-instance"
  cluster_identifier = aws_rds_cluster.cluster.id
  instance_class = "db.r5.large"
  engine = aws_rds_cluster.cluster.engine
  engine_version = aws_rds_cluster.cluster.engine_version
  db_subnet_group_name = aws_db_subnet_group.subnetGroup.name
  copy_tags_to_snapshot = true
  db_parameter_group_name = "default.aurora-postgresql17"
  monitoring_interval = 60 # Valid Values: 0, 1, 5, 10, 15, 30, 60.
  monitoring_role_arn = aws_iam_role.monitoring-role.arn

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-instance"
    },
    var.tags
  )
}

resource "aws_route53_record" "latencyRecord" {
  count = (var.route53_zone_id != "") && (var.route53_domain != "") ? 1 : 0
  zone_id = var.route53_zone_id
  name = var.route53_subdomain != "" ? "${var.route53_subdomain}.${var.route53_domain}" : "${var.route53_domain}"
  type = "A"
  set_identifier = var.region

  latency_routing_policy {
    region = var.region
  }

  alias {
    name = aws_lb.loadBalancer.dns_name
    zone_id = aws_lb.loadBalancer.zone_id
    evaluate_target_health = true
  }
}

module "cert" {
  source = "../certificate-module"

  domainName = var.route53_subdomain != "" ? "${var.route53_subdomain}.${var.route53_domain}" : "${var.route53_domain}"
  zoneId = var.route53_zone_id

  region = var.region

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-cert"
    },
    var.tags
  )
}

resource "aws_lb" "loadBalancer" {
  name = "${var.baseName}-${var.region}-lb"
  internal = false
  load_balancer_type = "application"
  security_groups = [aws_security_group.loadBalancerSecurityGroup.id]
  subnets = [
    aws_subnet.publicSubnetA.id,
    aws_subnet.publicSubnetB.id,
    aws_subnet.publicSubnetC.id
  ]

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lb"
    },
    var.tags
  )
}

resource "aws_lb_listener" "https_listener" {
  load_balancer_arn = aws_lb.loadBalancer.arn
  port = "443"
  protocol = "HTTPS"
  ssl_policy = "ELBSecurityPolicy-2016-08"
  certificate_arn = module.cert.certificateArn

  default_action {
    type = "forward"
    target_group_arn = aws_lb_target_group.http_target.arn
  }

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-https_listener"
    },
    var.tags
  )
}

resource "aws_lb_target_group" "http_target" {
  name = "${var.baseName}-${var.region}-HTTP-target"
  port = 3000
  protocol = "HTTP"
  protocol_version = "HTTP1"
  target_type = "ip"
  vpc_id = aws_vpc.vpc.id

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-http_target"
    },
    var.tags
  )
}

resource "aws_ecs_cluster" "cluster" {
  name = "${var.baseName}-${var.region}-cluster"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-cluster"
    },
    var.tags
  )
}

resource "aws_cloudwatch_log_group" "taskdef_log_group" {
  name = "/aws/lambda/${aws_ecs_cluster.cluster.name}"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-cluster"
    },
    var.tags
  )
}

resource "aws_ecs_service" "service" {
  name = "${var.baseName}-${var.region}-service"
  cluster = aws_ecs_cluster.cluster.id
  task_definition = aws_ecs_task_definition.wikijs.arn
  desired_count = var.primary ? 1 : 0
  launch_type = "FARGATE"
  enable_ecs_managed_tags = true
  enable_execute_command = true

  load_balancer {
    target_group_arn = aws_lb_target_group.http_target.arn
    container_name = "${var.baseName}-${var.region}-container"
    container_port = 3000
  }

  network_configuration {
    subnets = [
      aws_subnet.privateSubnetA.id,
      aws_subnet.privateSubnetB.id,
      aws_subnet.privateSubnetC.id
    ]
    security_groups = [ aws_security_group.ecsSecurityGroup.id ]
  }

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-service"
    },
    var.tags
  )
}

resource "aws_ecs_task_definition" "wikijs" {
  family = "${var.baseName}-${var.region}-taskdef"
  requires_compatibilities = ["FARGATE"]
  network_mode = "awsvpc"
  cpu = 2048
  memory = 4096
  execution_role_arn = aws_iam_role.ECSTaskExecutionRole.arn
  task_role_arn = aws_iam_role.ECSTaskRole.arn

  container_definitions = <<TASK_DEFINITION
[
  {
    "name": "${var.baseName}-${var.region}-container",
    "image": "${docker_registry_image.wikijs.name}",
    "essential": true,
    "portMappings": [
      {
        "containerPort": 3000,
        "protocol": "tcp"
      }
    ],
    "environment": [
      {
        "name": "PORT",
        "value": "3000"
      },
      {
        "name": "DB_SSL",
        "value": "true"
      },
      {
        "name": "HA_ACTIVE",
        "value": "true"
      },
      {
        "name": "DB_TYPE",
        "value": "postgres"
      },
      {
        "name": "DB_HOST",
        "value": "${var.primary ? aws_rds_cluster.cluster.endpoint : aws_rds_cluster.cluster.reader_endpoint}"
      },
      {
        "name": "DB_NAME",
        "value": "${var.database_name}"
      },
      {
        "name": "DB_SSL_CA",
        "value": "${jsondecode(aws_lambda_invocation.database_certificate.result)["response"]}"
      },
      {
        "name": "RDS_SECRET",
        "value": "${local.regional_rds_secret_arn}"
      },
      {
        "name": "LOG_LEVEL",
        "value": "debug"
      }
    ],
    "logConfiguration": {
      "logDriver": "awslogs",
      "options": {
        "awslogs-group": "${aws_cloudwatch_log_group.taskdef_log_group.name}",
        "awslogs-region": "${var.region}",
        "awslogs-stream-prefix": "ecs"
      }
    }
  }
]
TASK_DEFINITION

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture = "X86_64"
  }

  depends_on = [
    aws_rds_cluster_instance.instance
  ]

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-taskdef"
    },
    var.tags
  )
}

resource "aws_lambda_function" "database_function" {
  count = var.primary ? 1 : 0

  function_name = "${var.baseName}-${var.region}-database_function"
  role = aws_iam_role.lambda_database_role[0].arn
  runtime = "nodejs22.x"
  handler = "createDatabase.handler"
  s3_bucket = var.artifact_bucket
  s3_key = var.artifact_key
  vpc_config {
    subnet_ids = [
      aws_subnet.privateSubnetA.id,
      aws_subnet.privateSubnetB.id,
      aws_subnet.privateSubnetC.id
    ]
    security_group_ids = [ aws_security_group.lambdaSecurityGroup[0].id ]
  }

  environment {
    variables = {
      SECRET_ARN = local.regional_rds_secret_arn
    }
  }

  depends_on = [
    aws_rds_cluster_instance.instance,
    aws_iam_role_policy_attachment.lambda_database_role_AWSLambdaVPCAccessExecutionRole,
    aws_iam_role_policy_attachment.lambda_database_role_policy_attachment
  ]

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-database_function"
    },
    var.tags
  )
}

resource "aws_cloudwatch_log_group" "lambda_function_log_group" {
  count = var.primary ? 1 : 0

  name = "/aws/lambda/${aws_lambda_function.database_function[0].function_name}"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-lambda_function_log_group"
    },
    var.tags
  )
}

# Database creator
resource "aws_lambda_invocation" "database_creator" {
  count = var.primary ? 1 : 0

  function_name = aws_lambda_function.database_function[0].function_name

  input = jsonencode({
    database_name = var.database_name
  })
}

resource "aws_ecr_repository" "ecr_repo" {
  name = "${var.baseName}-${var.region}-ecr-repo"
  image_tag_mutability = "MUTABLE"
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-ecr_repo"
    },
    var.tags
  )
}

# Build
resource "docker_image" "wikijs" {
  name = "${aws_ecr_repository.ecr_repo.repository_url}:latest"

  build {
    context = "."
    tag = ["wikijs:latest"]
  }
  
  triggers = {
    dir_sha1 = sha1(join("", [
      for f in fileset(".", "**") : filesha1(f)
      if !startswith(f, ".terraform/") && !startswith(f, ".git/")
    ]))
  }
}

resource "docker_registry_image" "wikijs" {
  name = docker_image.wikijs.name
  keep_remotely = true
  triggers = {
    # new image_id = new image = push the new image
    image_id = docker_image.wikijs.image_id
  }
}

resource "aws_s3_object" "artifact" {
  bucket = "${var.accountId}-${var.region}-tfstate-bucket"
  key = "module-lambda-zip.zip"
  source = "${var.buildDir}/${var.artifactName}"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-module-artifact"
    },
    var.tags
  )
}

resource "aws_lambda_function" "database_certificate_function" {
  function_name = "${var.baseName}-${var.region}-database_certificate_function"
  role = aws_iam_role.lambda_database_certificate_role.arn
  runtime = "nodejs22.x"
  handler = "getAuroraCertificate.handler"
  s3_bucket = aws_s3_object.artifact.bucket
  s3_key = aws_s3_object.artifact.key

  depends_on = [
    aws_iam_role_policy_attachment.lambda_database_certificate_role_policy_attachment
  ]

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-database_certificate_function"
    },
    var.tags
  )
}

resource "aws_cloudwatch_log_group" "database_certificate_function_log_group" {
  name = "/aws/lambda/${aws_lambda_function.database_certificate_function.function_name}"

  tags = merge(
    {
      Name = "${var.baseName}-${var.region}-database_certificate_function_log_group"
    },
    var.tags
  )
}

resource "aws_lambda_invocation" "database_certificate" {
  function_name = aws_lambda_function.database_certificate_function.function_name

  input = jsonencode({
    region = var.region
  })
}
