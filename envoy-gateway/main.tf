resource "helm_release" "routing_controller" {
  name       = "envoy-gateway"
  repository = "oci://docker.io/envoyproxy"
  chart      = "gateway-helm"
  version    = "1.8.0"

  namespace        = local.namespace
  create_namespace = false
  timeout          = 900

  values = [
    yamlencode({
      config = {
        envoyGateway = {
          extensionApis = {
            enableEnvoyPatchPolicy = true
          }
        }
      }
      telemetry = {
        metrics = {
          prometheus = {
            enabled = true
          }
        }
      }
      envoyProxy = {
        bootstrap = {
          stats_config = {
            stats_matcher = {
              inclusion_list = {
                patterns = [
                  { prefix = "cluster." },
                  { prefix = "http." }
                ]
              }
            }
          }
        }
      }
    })
  ]
}

resource "helm_release" "routing_config" {
  name      = "envoy-config"
  chart     = "${path.module}/envoy-config-chart"
  namespace = local.namespace

  values = [
    yamlencode({
      namespace       = local.namespace
      targetNamespace = local.targetNamespace
      
      tls = {
        secretName = "mock-gateway-tls"
      }

      backendTLS = {
        enabled   = true
        caRefName = "backend-ca"
      }

      retries = {
        perRetryTimeout = "30s"
      }

      services = {
        service1 = {
          pathPrefix        = "/service1"
          port              = 8046
          timeout           = "120s"
          backendTLSEnabled = true
          rateLimit = {
            enabled       = true
            maxTokens     = 400
            tokensPerFill = 100
            fillInterval  = "1s"
          }
        }
        service2 = {
          pathPrefix        = "/api/v2"
          port              = 8080
          timeout           = "60s"
          backendTLSEnabled = false
          rateLimit = {
            enabled = false
          }
        }
      }

      chartHash = local.chart_hash
    })
  ]

  timeout = 600

  depends_on = [
    helm_release.routing_controller,
    kubernetes_config_map.backend_ca,
    kubernetes_secret.frontend_tls
  ]
}
