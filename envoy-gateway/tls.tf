# ==========================================
# 🔒 1. FRONTEND EDGE CERTIFICATE (Envoy Ingress)
# ==========================================
resource "tls_private_key" "frontend_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "frontend_cert" {
  private_key_pem = tls_private_key.frontend_key.private_key_pem

  subject {
    common_name  = var.app_url
    organization = "testing-edge"
  }

  validity_period_hours = 24 * 365
  allowed_uses          = ["key_encipherment", "digital_signature", "server_auth"]
  
  # Integrates both your user-facing app URL and your AWS infra balance point
  dns_names = [
    var.app_url,
    var.alb_url,
    "localhost"
  ]
}

resource "kubernetes_secret" "frontend_tls" {
  metadata {
    name      = "mock-gateway-tls"
    namespace = local.namespace
  }

  type = "kubernetes.io/tls"

  data = {
    "tls.crt" = tls_self_signed_cert.frontend_cert.cert_pem
    "tls.key" = tls_private_key.frontend_key.private_key_pem
  }
}

# ==========================================
# 🛡️ 2. BACKEND MUTUAL CERTIFICATE (Internal Mesh)
# ==========================================
resource "tls_private_key" "backend_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "backend_cert" {
  private_key_pem = tls_private_key.backend_key.private_key_pem

  subject {
    common_name  = "internal-services"
    organization = "testing"
  }

  validity_period_hours = 24 * 365
  allowed_uses          = ["key_encipherment", "digital_signature", "server_auth"]

  dns_names = [
    "service1",
    "service1.${local.targetNamespace}.svc.cluster.local",
    "service2",
    "service2.${local.targetNamespace}.svc.cluster.local"
  ]
}

resource "kubernetes_config_map" "backend_ca" {
  metadata {
    name      = "backend-ca"
    namespace = local.namespace
  }

  data = {
    "ca.crt" = tls_self_signed_cert.backend_cert.cert_pem
  }
}
