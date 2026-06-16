resource "kubernetes_namespace" "managed_namespaces" {
  for_each = toset([var.namespace, var.targetNamespace])

  metadata {
    name = each.value

    annotations = {
      "managed-by" = "terraform"
    }
  }
}

locals {
  namespace = kubernetes_namespace.managed_namespaces[var.namespace].metadata[0].name
  targetNamespace = kubernetes_namespace.managed_namespaces[var.targetNamespace].metadata[0].name
}


locals {
  unique_hosts = distinct([var.alb_url, var.app_url]) 
}

locals {
  chart_files = fileset("${path.module}/envoy-config-chart", "**")
  chart_hash  = sha256(join("", [
    for f in local.chart_files : filesha256("${path.module}/envoy-config-chart/${f}")
  ]))
}