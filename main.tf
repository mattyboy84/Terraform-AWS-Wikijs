terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "~> 6.20.0"
    }
    random = {
      source = "hashicorp/random"
    }
    docker = {
      source = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
  # This is configured via 'terraform init'
  backend "s3" {
  }
}

data "aws_ecr_authorization_token" "ecr" {
}

provider "docker" {
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr.user_name
    password = data.aws_ecr_authorization_token.ecr.password
  }
}

data "aws_ecr_authorization_token" "ecr_use1" {
  provider = aws.use1
}
provider "docker" {
  alias = "use1"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_use1.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_use1.user_name
    password = data.aws_ecr_authorization_token.ecr_use1.password
  }
}

data "aws_ecr_authorization_token" "ecr_use2" {
  provider = aws.use2
}
provider "docker" {
  alias = "use2"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_use2.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_use2.user_name
    password = data.aws_ecr_authorization_token.ecr_use2.password
  }
}

data "aws_ecr_authorization_token" "ecr_usw1" {
  provider = aws.usw1
}
provider "docker" {
  alias = "usw1"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_usw1.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_usw1.user_name
    password = data.aws_ecr_authorization_token.ecr_usw1.password
  }
}

data "aws_ecr_authorization_token" "ecr_usw2" {
  provider = aws.usw2
}
provider "docker" {
  alias = "usw2"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_usw2.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_usw2.user_name
    password = data.aws_ecr_authorization_token.ecr_usw2.password
  }
}

data "aws_ecr_authorization_token" "ecr_euc1" {
  provider = aws.euc1
}
provider "docker" {
  alias = "euc1"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_euc1.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_euc1.user_name
    password = data.aws_ecr_authorization_token.ecr_euc1.password
  }
}

data "aws_ecr_authorization_token" "ecr_euw1" {
  provider = aws.euw1
}
provider "docker" {
  alias = "euw1"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_euw1.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_euw1.user_name
    password = data.aws_ecr_authorization_token.ecr_euw1.password
  }
}

data "aws_ecr_authorization_token" "ecr_euw2" {
  provider = aws.euw2
}
provider "docker" {
  alias = "euw2"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_euw2.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_euw2.user_name
    password = data.aws_ecr_authorization_token.ecr_euw2.password
  }
}

data "aws_ecr_authorization_token" "ecr_euw3" {
  provider = aws.euw3
}
provider "docker" {
  alias = "euw3"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_euw3.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_euw3.user_name
    password = data.aws_ecr_authorization_token.ecr_euw3.password
  }
}

data "aws_ecr_authorization_token" "ecr_eun1" {
  provider = aws.eun1
}
provider "docker" {
  alias = "eun1"
  registry_auth {
    address = data.aws_ecr_authorization_token.ecr_eun1.proxy_endpoint
    username = data.aws_ecr_authorization_token.ecr_eun1.user_name
    password = data.aws_ecr_authorization_token.ecr_eun1.password
  }
}

provider "aws" {
  region = "us-east-1"
  alias = "use1"
}
provider "aws" {
  region = "us-east-2"
  alias = "use2"
}
provider "aws" {
  region = "us-west-1"
  alias = "usw1"
}
provider "aws" {
  region = "us-west-2"
  alias = "usw2"
}
provider "aws" {
  region = "eu-central-1"
  alias = "euc1"
}
provider "aws" {
  region = "eu-west-1"
  alias = "euw1"
}
provider "aws" {
  region = "eu-west-2"
  alias = "euw2"
}
provider "aws" {
  region = "eu-west-3"
  alias = "euw3"
}
provider "aws" {
  region = "eu-north-1"
  alias = "eun1"
}

resource "null_resource" "install" {
  provisioner "local-exec" {
    working_dir = "${path.module}/src"
    command = "npm install"
  }

  triggers = {
    package_sha1 = filesha1("src/package.json")
  }
}

data "archive_file" "lambdazip" {
  type = "zip"
  output_path = "${var.buildDir}/${var.artifactName}"
  source_dir = "${path.module}/src/"

  depends_on = [
    null_resource.install
  ]
}

resource "aws_s3_object" "artifact" {
  bucket = "${data.aws_caller_identity.this.account_id}-${var.primaryRegion}-tfstate-bucket"
  key = "${var.artifactName}"
  source = "${var.buildDir}/${var.artifactName}"
}

data "aws_caller_identity" "this" {}

data "aws_route53_zone" "route53_domain_zone" {
  count = var.domain != "" ? 1 : 0
  name = var.domain
}

resource "aws_rds_global_cluster" "globalCluster" {
  global_cluster_identifier = "${var.baseName}-global-cluster"
  engine = "aurora-postgresql"
  engine_version = "17.4"
  force_destroy = true
  storage_encrypted = true
}

resource "aws_kms_key" "kmsKey" {
  description = "A KMS key"
  deletion_window_in_days = 7
  key_usage = "ENCRYPT_DECRYPT"
  customer_master_key_spec = "SYMMETRIC_DEFAULT"
  multi_region = true
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "key-default-1"
    Statement = [
      {
        Sid = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.this.account_id}:root"
        },
        Action = "kms:*"
        Resource = "*"
      }
    ]
  })
}

resource "aws_secretsmanager_secret" "secret" {
  name_prefix = "${var.baseName}-rds-secret-"
  
  # dynamic block adds a repeated 'replica' block to replicate the secret to all configured secondary regions.
  dynamic "replica" {
    for_each = var.secondaryRegions
    content {
      region = replica.value
    }
  }
}

resource "random_password" "password" {
  length = 16
  special = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "aws_secretsmanager_secret_version" "secret_value" {
  secret_id = aws_secretsmanager_secret.secret.id
  secret_string = jsonencode({
    username = var.databaseUsername
    password = random_password.password.result
    port = var.databasePort
    engine = aws_rds_global_cluster.globalCluster.engine
    host = aws_rds_global_cluster.globalCluster.endpoint
  })
}

module "primary" {
  source = "./module"
  providers = {
    docker = docker
  }
  region = var.primaryRegion
  accountId = data.aws_caller_identity.this.account_id

  primary = true

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn
  rds_username = var.databaseUsername
  rds_password = random_password.password.result

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id = (var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain

  artifact_bucket = aws_s3_object.artifact.bucket
  artifact_key = aws_s3_object.artifact.key
  artifact_source = aws_s3_object.artifact.source
  tags = {
    Environment = "Dev"
  }
  depends_on = [ aws_secretsmanager_secret_version.secret_value ]
}

module "secondary-use1" {
  count = contains(var.secondaryRegions, "us-east-1") && var.primaryRegion != "us-east-1" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.use1
    docker = docker.use1
  }
  region = "us-east-1"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary ]
}

module "secondary-use2" {
  count = contains(var.secondaryRegions, "us-east-2") && var.primaryRegion != "us-east-2" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.use2
    docker = docker.use2
  }
  region = "us-east-2"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-use1 ]
}

module "secondary-usw1" {
  count = contains(var.secondaryRegions, "us-west-1") && var.primaryRegion != "us-west-1" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.usw1
    docker = docker.usw1
  }
  region = "us-west-1"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-use2 ]
}

module "secondary-usw2" {
  count = contains(var.secondaryRegions, "us-west-2") && var.primaryRegion != "us-west-2" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.usw2
    docker = docker.usw2
  }
  region = "us-west-2"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-usw1 ]
}

module "secondary-euc1" {
  count = contains(var.secondaryRegions, "eu-central-1") && var.primaryRegion != "eu-central-1" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.euc1
    docker = docker.euc1
  }
  region = "eu-central-1"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-usw2 ]
}

module "secondary-euw1" {
  count = contains(var.secondaryRegions, "eu-west-1") && var.primaryRegion != "eu-west-1" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.euw1
    docker = docker.euw1
  }
  region = "eu-west-1"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-euc1 ]
}

module "secondary-euw2" {
  count = contains(var.secondaryRegions, "eu-west-2") && var.primaryRegion != "eu-west-2" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.euw2
    docker = docker.euw2
  }
  region = "eu-west-2"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-euw1 ]
}

module "secondary-euw3" {
  count = contains(var.secondaryRegions, "eu-west-3") && var.primaryRegion != "eu-west-3" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.euw3
    docker = docker.euw3
  }
  region = "eu-west-3"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-euw2 ]
}

module "secondary-eun1" {
  count = contains(var.secondaryRegions, "eu-north-1") && var.primaryRegion != "eu-north-1" ? 1 : 0
  source = "./module"
  providers = {
    aws = aws.eun1
    docker = docker.eun1
  }
  region = "eu-north-1"
  accountId = data.aws_caller_identity.this.account_id

  vpcCIDR = var.vpcCIDR
  baseName = var.baseName
  databasePort = var.databasePort

  rds_secret_arn = aws_secretsmanager_secret.secret.arn

  kms_key_arn = aws_kms_key.kmsKey.arn
  kms_key_id = aws_kms_key.kmsKey.id

  global_cluster_identifier = aws_rds_global_cluster.globalCluster.id
  global_cluster_engine = aws_rds_global_cluster.globalCluster.engine
  global_cluster_engine_version = aws_rds_global_cluster.globalCluster.engine_version

  route53_zone_id =(var.domain != "") ? data.aws_route53_zone.route53_domain_zone[0].id : null
  route53_domain = var.domain
  route53_subdomain = var.subdomain
  tags = {
    Environment = "Dev"
  }
  depends_on = [ module.primary, module.secondary-euw3 ]
}
