output "global_cluster_endpoint" {
  value = aws_rds_global_cluster.globalCluster.endpoint
}

output "primary_cluster_id" {
  value = module.primary.cluster_id
}

output "primary_cluster_arn" {
  value = module.primary.cluster_arn
}

output "primary_database_name" {
  value = module.primary.cluster_database_name
}

output "primary_reader_endpoint" {
  value = module.primary.cluster_reader_endpoint
}

output "primary_cluster_endpoint" {
  value = module.primary.cluster_endpoint
}

output "primary_cluster_instance_arn" {
  value = module.primary.cluster_instance_arn
}

output "primary_cluster_instance_endpoint" {
  value = module.primary.cluster_instance_endpoint
}

output "primary_cluster_instance_writer" {
  value = module.primary.cluster_instance_writer
}

output "primary_cluster_instance_id" {
  value = module.primary.cluster_instance_id
}
