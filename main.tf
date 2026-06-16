# module "config" {
#   source = "Inviction-Labs/deepmerge/null"
#   version = "0.1.5"

#   maps = [
#       yamldecode(file("env-values.yaml"))
#   ]
# }

locals {
  config = yamldecode(file("${path.module}/env-values.yaml"))
}

module "envoy-gateway" {
  source = "./envoy-gateway"

  aws_account_id  = local.config.aws_account_id
  region          = local.config.region
  alb_url         = local.config.alb_url
  app_url         = local.config.app_url
  namespace       = local.config.namespace
  targetNamespace = local.config.targetNamespace

  providers = {
    helm       = helm
    kubernetes = kubernetes
  }
}