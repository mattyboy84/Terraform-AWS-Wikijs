variable "artifact_bucket" {
  type = string
  default = ""
}

variable "artifact_key" {
  type = string
  default = ""
}

variable "artifact_source" {
  type = string
  default = ""
}

variable "vpcCIDR" {
  type = string
}

variable "baseName" {
  type = string
}

variable "region" {
  type = string
}

variable "accountId" {
  type = string
}

variable "databasePort" {
  type = string
}

variable "tags" {
  type = map(string)
  default = {}
}

variable "global_cluster_identifier" {
  type = string
  default = ""
}

variable "global_cluster_engine" {
  type = string
  default = ""
}

variable "global_cluster_engine_version" {
  type = string
  default = ""
}

variable "primary" {
  type = bool
  default = false
}

variable "kms_key_arn" {
  type = string
  default = ""
}

variable "kms_key_id" {
  type = string
  default = ""
}

variable "rds_secret_arn" {
  type = string
  default = ""
}
variable "rds_username" {
  type = string
  default = ""
}
variable "rds_password" {
  type = string
  default = ""
}
variable "route53_zone_id" {
  type = string
  default = ""
}
variable "route53_domain" {
  type = string
  default = ""
}

variable "route53_subdomain" {
  type = string
  default = ""
}

variable "database_name" {
  type = string
  default = "wikijs"
  description = "Name of the database to create in Aurora & configure wikijs to use"
}

variable "buildDir" {
  type = string
  default = ".terraform-build"
}

variable "artifactName" {
  type = string
  default = "lambda-zip.zip"
}