

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority)
  token                  = data.aws_eks_cluster_auth.this.token
}


locals {
  services = [
    { name = "ui",       image = "<account-id>.dkr.ecr.us-east-1.amazonaws.com/ui:latest",       replicas = 2, type = "LoadBalancer" },
    { name = "catalog",  image = "<account-id>.dkr.ecr.us-east-1.amazonaws.com/catalog:latest",  replicas = 2, type = "ClusterIP" },
    { name = "orders",   image = "<account-id>.dkr.ecr.us-east-1.amazonaws.com/orders:latest",   replicas = 2, type = "ClusterIP" },
    { name = "carts",    image = "<account-id>.dkr.ecr.us-east-1.amazonaws.com/carts:latest",    replicas = 2, type = "ClusterIP" },
    { name = "checkout", image = "<account-id>.dkr.ecr.us-east-1.amazonaws.com/checkout:latest", replicas = 2, type = "ClusterIP" },
  ]
}

resource "kubernetes_deployment" "services" {
  for_each = { for s in local.services : s.name => s }

  metadata {
    name = each.value.name
    labels = {
      app = each.value.name
    }
  }

  spec {
    replicas = each.value.replicas

    selector {
      match_labels = {
        app = each.value.name
      }
    }

    template {
      metadata {
        labels = {
          app = each.value.name
        }
      }

      spec {
        container {
          name  = each.value.name
          image = each.value.image

          port {
            container_port = 80
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "services" {
  for_each = { for s in local.services : s.name => s }

  metadata {
    name = each.value.name
  }

  spec {
    selector = {
      app = each.value.name
    }

    port {
      port        = 80
      target_port = 80
    }

    type = each.value.type
  }
}
