# Local Kubernetes cluster (kind = Kubernetes IN Docker).
# The same pattern applies to EKS/AKS/GKE: swap this resource for the
# cloud provider's cluster module and keep the Helm layer unchanged.
resource "kind_cluster" "this" {
  name            = var.cluster_name
  node_image      = "kindest/node:${var.kubernetes_version}"
  wait_for_ready  = true
  kubeconfig_path = pathexpand("~/.kube/${var.cluster_name}.config")

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"
    }

    dynamic "node" {
      for_each = range(var.worker_count)
      content {
        role = "worker"
      }
    }
  }
}

provider "helm" {
  kubernetes {
    host                   = kind_cluster.this.endpoint
    cluster_ca_certificate = kind_cluster.this.cluster_ca_certificate
    client_certificate     = kind_cluster.this.client_certificate
    client_key             = kind_cluster.this.client_key
  }
}

# Argo CD, the GitOps controller.
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 600

  values = [file("${path.module}/values/argocd.yaml")]
}

# The Argo CD Application that points at k8s/overlays/dev in this repo.
# Installed with the argocd-apps chart so Terraform doesn't need the
# Application CRD to exist at plan time.
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.2"
  namespace  = "argocd"

  values = [templatefile("${path.module}/values/argocd-apps.yaml.tftpl", {
    repo_url        = var.app_repo_url
    target_revision = var.app_target_revision
  })]

  depends_on = [helm_release.argocd]
}
