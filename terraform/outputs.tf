########################################################
# Atlas-10: Outputs — consumed by pipeline stages
########################################################

output "resource_group_name" {
  description = "Resource group name for all Atlas-10 resources"
  value       = module.infra.resource_group_name
}

output "acr_name" {
  description = "ACR name for docker push"
  value       = module.infra.acr_name
}

output "acr_login_server" {
  description = "ACR login server FQDN"
  value       = module.infra.acr_login_server
}

output "aks_cluster_name" {
  description = "AKS cluster name for kubectl config"
  value       = module.infra.aks_cluster_name
}