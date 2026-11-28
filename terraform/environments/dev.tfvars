project_name           = "atlas-10"
environment            = "dev"
location               = "centralindia"
aks_node_count         = 1
aks_node_size          = "Standard_B2s"
os_disk_size_gb        = 30
aks_kubernetes_version = "1.31.2"

tags = {
  project     = "atlas-10-k8s-networking"
  environment = "dev"
  team        = "platform"
  cost-center = "atlas-learning"
  created-by  = "terraform"
  managed-by  = "azure-devops"
  destroy-by  = "end-of-day"
}