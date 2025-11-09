terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    time = {
      source = "hashicorp/time"
    }
  }
}

resource "aws_acm_certificate" "certificate" {
  domain_name = var.domainName
  subject_alternative_names = var.subject_alternative_names
  validation_method = var.validationMethod
  options {
    export = "ENABLED"
  }

  tags = var.tags
}

resource "aws_route53_record" "validationRecords" {
  for_each = {
    for dvo in aws_acm_certificate.certificate.domain_validation_options : dvo.domain_name => {
      name = dvo.resource_record_name
      record = dvo.resource_record_value
      type = dvo.resource_record_type
    }
  }
  
  allow_overwrite = true
  name = each.value.name
  records = [each.value.record]
  ttl = 60
  type = each.value.type
  zone_id = var.zoneId
}

resource "aws_acm_certificate_validation" "certificateValidation" {
  certificate_arn = aws_acm_certificate.certificate.arn

  depends_on = [aws_route53_record.validationRecords]
}
