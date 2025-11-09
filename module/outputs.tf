output "cluster_id" {
  value = aws_rds_cluster.cluster.id
}

output "cluster_arn" {
  value = aws_rds_cluster.cluster.arn
}

output "cluster_database_name" {
  value = aws_rds_cluster.cluster.database_name
}

output "cluster_reader_endpoint" {
  value = aws_rds_cluster.cluster.reader_endpoint
}

output "cluster_endpoint" {
  value = aws_rds_cluster.cluster.endpoint
}

output "cluster_instance_arn" {
  value = aws_rds_cluster_instance.instance.arn
}

output "cluster_instance_endpoint" {
  value = aws_rds_cluster_instance.instance.endpoint
}

output "cluster_instance_writer" {
  value = aws_rds_cluster_instance.instance.writer
}

output "cluster_instance_id" {
  value = aws_rds_cluster_instance.instance.id
}
