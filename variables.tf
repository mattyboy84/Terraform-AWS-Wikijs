variable "buildDir" {
  type = string
  default = ".terraform-build"
}

variable "artifactName" {
  type = string
  default = "lambda-zip.zip"
}

variable "baseName" {
  type = string
  default = "tf-wikijs"
}
variable "vpcCIDR" {
  type = string
  default = "10.54.0.0/16"
}

variable "databasePort" {
  type = string
  default = "5432"
}

variable "databaseUsername" {
  type = string
  default = "test"
}

variable "domain" {
  type = string
  default = "domain.co.uk"
}

variable "subdomain" {
  type = string
  default = "wikijs"
}

variable "primaryRegion" {
  type = string
  default = "eu-west-2"

  validation {
    condition = contains([
      "us-east-1",
      "us-east-2",
      "us-west-1",
      "us-west-2",
      "eu-west-1",
      "eu-west-2",
      "eu-west-3",
      "eu-north-1"
    ],
    var.primaryRegion)
    error_message = "Input needs to be a valid AWS Region"
  }
}

variable "secondaryRegions" {
  type = list(string)
  default = [
    "us-east-1",
    # "eu-west-1",
    # "eu-west-3"
  ]

  validation {
    condition = alltrue([
      for region in var.secondaryRegions : contains([
        "us-east-1",
        "us-east-2",
        "us-west-1",
        "us-west-2",
        "eu-central-1",
        "eu-west-1",
        "eu-west-2",
        "eu-west-3",
        "eu-north-1"
      ], region)
    ])
    error_message = "All values in secondaryRegions must be valid AWS Region names"
  }

  validation {
    condition = !contains(var.secondaryRegions, var.primaryRegion)
    error_message = "secondaryRegions cannot contain the primaryRegion. Each region must be unique."
  }
}
