

provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}

resource "helm_release" "retail" {
  name       = "retail-store"
  chart      = "./helm-retail"
  namespace  = "default"
}
