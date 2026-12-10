variable "cluster_name" {
  description = "Name of the local kind cluster."
  type        = string
  default     = "devops-lab"
}

variable "kubernetes_version" {
  description = "kindest/node image tag (Kubernetes version)."
  type        = string
  default     = "v1.31.0"
}

variable "worker_count" {
  description = "Number of worker nodes in the cluster."
  type        = number
  default     = 1

  validation {
    condition     = var.worker_count >= 0 && var.worker_count <= 3
    error_message = "worker_count must be between 0 and 3 for a local lab."
  }
}

variable "argocd_chart_version" {
  description = "Version of the argo-cd Helm chart."
  type        = string
  default     = "7.7.0"
}

variable "app_repo_url" {
  description = "Git repository Argo CD watches."
  type        = string
  default     = "https://github.com/LuECar/Devops-lab.git"
}

variable "app_target_revision" {
  description = "Branch Argo CD tracks."
  type        = string
  default     = "main"
}
