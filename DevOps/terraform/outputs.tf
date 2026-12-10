output "kubeconfig_path" {
  description = "Path to the kubeconfig for the lab cluster."
  value       = kind_cluster.this.kubeconfig_path
}

output "next_steps" {
  description = "How to reach Argo CD and the app."
  value       = <<-EOT
    export KUBECONFIG=${kind_cluster.this.kubeconfig_path}
    kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
    kubectl -n argocd port-forward svc/argocd-server 8080:443   # https://localhost:8080 (user: admin)
    kubectl -n devops-lab-dev port-forward svc/devops-lab 3000:80 # http://localhost:3000
  EOT
}
