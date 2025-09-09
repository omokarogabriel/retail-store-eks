provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority)
  token                  = data.aws_eks_cluster_auth.current.token
  load_config_file       = false
}

data "aws_eks_cluster_auth" "current" {
  name = module.eks.cluster_name
}


variable "namespace" {
  default = "default"
}

variable "app_images" {
  type = map(string)
  default = {
    ui       = "<ACCOUNT/REGISTRY>/ui:latest"
    catalog  = "<ACCOUNT/REGISTRY>/catalog:latest"
    orders   = "<ACCOUNT/REGISTRY>/orders:latest"
    carts    = "<ACCOUNT/REGISTRY>/carts:latest"
    checkout = "<ACCOUNT/REGISTRY>/checkout:latest"
  }
}

variable "replicas" {
  default = 2
}


resource "kubernetes_secret" "db_creds" {
  metadata {
    name      = "db-creds"
    namespace = var.namespace
  }

  data = {
    mysql_root_password = base64encode("ChangeThisMySQLRootPassword")
    mysql_user_password = base64encode("ChangeThisMySQLUserPassword")
    pg_password         = base64encode("ChangeThisPostgresPassword")
    rabbitmq_password   = base64encode("ChangeThisRabbitPassword")
    redis_password      = base64encode("ChangeThisRedisPassword")  # optional for Redis auth
  }

  type = "Opaque"
}


locals {
  storage_size = "10Gi"
}

resource "kubernetes_persistent_volume_claim" "mysql_pvc" {
  metadata { name = "mysql-pvc"; namespace = var.namespace }
  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = { storage = local.storage_size }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "postgres_pvc" {
  metadata { name = "postgres-pvc"; namespace = var.namespace }
  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = { storage = local.storage_size }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "rabbitmq_pvc" {
  metadata { name = "rabbitmq-pvc"; namespace = var.namespace }
  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = { storage = local.storage_size }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "redis_pvc" {
  metadata { name = "redis-pvc"; namespace = var.namespace }
  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = { storage = local.storage_size }
    }
  }
}

# DynamoDB local doesn't strictly need persistence but we can create a PVC if you want data preserved
resource "kubernetes_persistent_volume_claim" "dynamodb_pvc" {
  metadata { name = "dynamodb-pvc"; namespace = var.namespace }
  spec {
    access_modes = ["ReadWriteOnce"]
    resources {
      requests = { storage = "2Gi" }
    }
  }
}


resource "kubernetes_deployment" "mysql" {
  metadata { name = "mysql"; namespace = var.namespace; labels = { app = "mysql" } }

  spec {
    replicas = 1
    selector { match_labels = { app = "mysql" } }

    template {
      metadata { labels = { app = "mysql" } }
      spec {
        container {
          name  = "mysql"
          image = "mysql:8.0"
          env {
            name  = "MYSQL_ROOT_PASSWORD"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "mysql_root_password" } }
          }
          env {
            name  = "MYSQL_DATABASE"
            value = "retail"
          }
          port { container_port = 3306 }
          volume_mount { name = "mysql-data"; mount_path = "/var/lib/mysql" }
        }

        volume {
          name = "mysql-data"
          persistent_volume_claim { claim_name = kubernetes_persistent_volume_claim.mysql_pvc.metadata[0].name }
        }
      }
    }
  }
}

resource "kubernetes_service" "mysql" {
  metadata { name = "mysql"; namespace = var.namespace; labels = { app = "mysql" } }
  spec {
    selector = { app = "mysql" }
    port { port = 3306; target_port = 3306 }
    type = "ClusterIP"
  }
}


resource "kubernetes_deployment" "postgres" {
  metadata { name = "postgres"; namespace = var.namespace; labels = { app = "postgres" } }
  spec {
    replicas = 1
    selector { match_labels = { app = "postgres" } }
    template {
      metadata { labels = { app = "postgres" } }
      spec {
        container {
          name  = "postgres"
          image = "postgres:15"
          env {
            name = "POSTGRES_PASSWORD"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "pg_password" } }
          }
          env { name = "POSTGRES_DB"; value = "retail" }
          port { container_port = 5432 }
          volume_mount { name = "pg-data"; mount_path = "/var/lib/postgresql/data" }
        }
        volume { name = "pg-data"; persistent_volume_claim { claim_name = kubernetes_persistent_volume_claim.postgres_pvc.metadata[0].name } }
      }
    }
  }
}

resource "kubernetes_service" "postgres" {
  metadata { name = "postgres"; namespace = var.namespace; labels = { app = "postgres" } }
  spec {
    selector = { app = "postgres" }
    port { port = 5432; target_port = 5432 }
    type = "ClusterIP"
  }
}



resource "kubernetes_deployment" "redis" {
  metadata { name = "redis"; namespace = var.namespace; labels = { app = "redis" } }
  spec {
    replicas = 1
    selector { match_labels = { app = "redis" } }
    template {
      metadata { labels = { app = "redis" } }
      spec {
        container {
          name  = "redis"
          image = "redis:7"
          command = ["redis-server", "--requirepass", "${base64decode(kubernetes_secret.db_creds.data["redis_password"])}"]
          port { container_port = 6379 }
          volume_mount { name = "redis-data"; mount_path = "/data" }
        }
        volume { name = "redis-data"; persistent_volume_claim { claim_name = kubernetes_persistent_volume_claim.redis_pvc.metadata[0].name } }
      }
    }
  }
}

resource "kubernetes_service" "redis" {
  metadata { name = "redis"; namespace = var.namespace; labels = { app = "redis" } }
  spec {
    selector = { app = "redis" }
    port { port = 6379; target_port = 6379 }
    type = "ClusterIP"
  }
}


resource "kubernetes_deployment" "rabbitmq" {
  metadata { name = "rabbitmq"; namespace = var.namespace; labels = { app = "rabbitmq" } }
  spec {
    replicas = 1
    selector { match_labels = { app = "rabbitmq" } }
    template {
      metadata { labels = { app = "rabbitmq" } }
      spec {
        container {
          name  = "rabbitmq"
          image = "rabbitmq:3-management"
          env {
            name  = "RABBITMQ_DEFAULT_USER"
            value = "rabbit"
          }
          env {
            name = "RABBITMQ_DEFAULT_PASS"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "rabbitmq_password" } }
          }
          port { container_port = 5672 }
          port { container_port = 15672 } # management
          volume_mount { name = "rabbitmq-data"; mount_path = "/var/lib/rabbitmq" }
        }
        volume { name = "rabbitmq-data"; persistent_volume_claim { claim_name = kubernetes_persistent_volume_claim.rabbitmq_pvc.metadata[0].name } }
      }
    }
  }
}

resource "kubernetes_service" "rabbitmq" {
  metadata { name = "rabbitmq"; namespace = var.namespace; labels = { app = "rabbitmq" } }
  spec {
    selector = { app = "rabbitmq" }
    port { port = 5672; target_port = 5672 }
    port { port = 15672; target_port = 15672; name = "management" }
    type = "ClusterIP"
  }
}



resource "kubernetes_deployment" "dynamodb_local" {
  metadata { name = "dynamodb-local"; namespace = var.namespace; labels = { app = "dynamodb-local" } }
  spec {
    replicas = 1
    selector { match_labels = { app = "dynamodb-local" } }
    template {
      metadata { labels = { app = "dynamodb-local" } }
      spec {
        container {
          name  = "dynamodb-local"
          image = "amazon/dynamodb-local:latest"
          args  = ["-jar", "DynamoDBLocal.jar", "-inMemory", "-sharedDb"]
          # If you want persistence, mount pvc; here we use in-memory for speed
          port { container_port = 8000 }
        }
      }
    }
  }
}

resource "kubernetes_service" "dynamodb_local" {
  metadata { name = "dynamodb-local"; namespace = var.namespace }
  spec {
    selector = { app = "dynamodb-local" }
    port { port = 8000; target_port = 8000 }
    type = "ClusterIP"
  }
}


###service
locals {
  services = [
    { name = "ui",       image = var.app_images["ui"],       replicas = var.replicas, type = "LoadBalancer" },
    { name = "catalog",  image = var.app_images["catalog"],  replicas = var.replicas, type = "ClusterIP" },
    { name = "orders",   image = var.app_images["orders"],   replicas = var.replicas, type = "ClusterIP" },
    { name = "carts",    image = var.app_images["carts"],    replicas = var.replicas, type = "ClusterIP" },
    { name = "checkout", image = var.app_images["checkout"], replicas = var.replicas, type = "ClusterIP" },
  ]
}

resource "kubernetes_deployment" "apps" {
  for_each = { for s in local.services : s.name => s }

  metadata {
    name      = each.value.name
    namespace = var.namespace
    labels    = { app = each.value.name }
  }

  spec {
    replicas = each.value.replicas
    selector { match_labels = { app = each.value.name } }

    template {
      metadata { labels = { app = each.value.name } }
      spec {
        container {
          name  = each.value.name
          image = each.value.image
          port { container_port = 80 }

          # Example: pass DB endpoints into pods; adapt names/keys as your app expects
          env {
            name  = "MYSQL_HOST"
            value = "mysql.${var.namespace}.svc.cluster.local"
          }
          env {
            name  = "MYSQL_USER"
            value = "root"
          }
          env {
            name  = "MYSQL_PASSWORD"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "mysql_root_password" } }
          }

          env {
            name  = "POSTGRES_HOST"
            value = "postgres.${var.namespace}.svc.cluster.local"
          }
          env {
            name  = "POSTGRES_PASSWORD"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "pg_password" } }
          }

          env {
            name  = "REDIS_HOST"
            value = "redis.${var.namespace}.svc.cluster.local"
          }
          env {
            name  = "REDIS_PASSWORD"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "redis_password" } }
          }

          env {
            name  = "RABBITMQ_HOST"
            value = "rabbitmq.${var.namespace}.svc.cluster.local"
          }
          env {
            name  = "RABBITMQ_PASSWORD"
            value_from { secret_key_ref { name = kubernetes_secret.db_creds.metadata[0].name; key = "rabbitmq_password" } }
          }

          env {
            name  = "DYNAMODB_LOCAL_ENDPOINT"
            value = "http://dynamodb-local.${var.namespace}.svc.cluster.local:8000"
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "apps" {
  for_each = { for s in local.services : s.name => s }

  metadata {
    name      = each.value.name
    namespace = var.namespace
    labels    = { app = each.value.name }
  }

  spec {
    selector = { app = each.value.name }

    port {
      port        = 80
      target_port = 80
    }

    type = each.value.type
  }
}
