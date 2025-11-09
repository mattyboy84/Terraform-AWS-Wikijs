output "certificateArn" {
  value = aws_acm_certificate.certificate.arn
}

output "certificateDomainName" {
  value = aws_acm_certificate.certificate.domain_name
}
