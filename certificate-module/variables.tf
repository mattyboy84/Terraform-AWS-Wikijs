variable "domainName" {
  type = string
}

variable "subject_alternative_names" {
  type    = list(string)
  default = []
}

variable "validationMethod" {
  type    = string
  default = "DNS"
}

variable "zoneId" {
  type = string
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "tags" {
  type    = map(string)
  default = {}
}
