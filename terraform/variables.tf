########################################################
# Atlas-10: Variables
########################################################

variable "project_name" {
  description = "Project identifier used in resource naming"
  type        = string
  default     = "atlas-10"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "centralindia"
}

variable "aks_node_count" {
  description = "Number of AKS nodes"
  type        = number
  default     = 1
}

variable "aks_node_size" {
  description = "VM SKU for AKS nodes — B2s for learning (cost-optimized)"
  type        = string
  default     = "Standard_B2s"
}

variable "os_disk_size_gb" {
  description = "OS disk size in GB — 30GB minimum for AKS"
  type        = number
  default     = 30
}

variable "aks_kubernetes_version" {
  description = "AKS Kubernetes version — check az aks get-versions --location centralindia"
  type        = string
}

variable "tags" {
  description = "Cost and ownership tags applied to every resource"
  type        = map(string)
  default = {
    project     = "atlas-10-k8s-networking"
    environment = "dev"
    team        = "platform"
    cost-center = "atlas-learning"
    created-by  = "terraform"
    managed-by  = "azure-devops"
    destroy-by  = "end-of-day"
  }
}