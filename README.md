# Production-Ready Kubernetes Gateway API Orchestrator (Envoy Gateway)

This repository provides a highly modular, enterprise-grade Ingress and Traffic Management fabric built on the modern **Kubernetes Gateway API** using **Envoy Gateway**. The complete lifecycle is managed declaratively via **Terraform (IaC)** and packaged dynamically using an adaptable **Helm Configuration Matrix**.

## 🏗️ Architectural Overview

This engine replaces legacy, annotation-heavy NGINX configurations with clean, decoupled, and strongly typed Custom Resource Definitions (CRDs).

- **Infrastructure Layer (Terraform):** Bootstraps the Envoy Gateway controller via Helm OCI registries and automates internal certificate provisioning.
- **Dynamic Configuration Layer (Helm):** Dynamically loop-generates routes, rate-limit profiles, and backend security boundaries based on configuration objects passed via `yamldecode`.


```
              ┌──────────────────────────────────────────────┐
              │                 Local Client                 │
              └──────────────────────┬───────────────────────┘
                                     │
                    HTTPS (Port-Forward 8443 -> 443)
                                     │
                                     ▼
              ┌──────────────────────────────────────────────┐
              │      Envoy Data Plane Proxy (Listener)       │
              │   - Enforces ClientTrafficPolicy Headers     │
              │   - Runs Edge Lua Request / Response WAF     │
              └──────────────────────┬───────────────────────┘
                                     │
                  Route Match Success (Host Matcher)
                                     │
                                     ▼
              ┌──────────────────────────────────────────────┐
              │              Upstream Service                │
              │        (Cleartext or BackendTLSMesh)         │
              └──────────────────────────────────────────────┘

```

> ⚠️ **CRITICAL INFRASTRUCTURE DESIGN NOTE (AWS ALB SNI HANDLING)**
> 
> In this configuration matrix, the `hostnames` property has been explicitly **omitted** from generated `HTTPRoute` resources. 
> 
> When chaining an upstream AWS Application Load Balancer (ALB) to an internal Envoy data plane via target groups, the ALB can drop or sanitize the original Client SNI verification extensions during downstream TLS renegotiation rounds. If `hostnames` restriction anchors are present on the `HTTPRoute`, Envoy will block valid traffic with unexplained `404 Not Found` messages. 
> 
> To circumvent this platform limitation safely, structural domain filtering is consolidated at the cryptographic layer (`envoy-gateway/tls.tf` server SAN verification), while internal packet switching maps cleanly onto path matrices.

---

## 🛡️ Key Enterprise Features

### 1. Dynamic Route Engine & mTLS Mesh Injection
Adding a microservice to the data plane requires no manifest duplication. Simply append the service contract parameters to your environment configuration profile:
- Automatically instantiates independent `HTTPRoute` resources matching specific criteria.
- Provisions a dedicated `BackendTLSPolicy` to enforce zero-trust end-to-end encryption from the Envoy data plane proxy down to the microservice pod, validated against an internal root CA.

### 2. Edge-Level Security Hardening & Lua Filters
- **Native Header Injection:** Uses `ClientTrafficPolicy` for optimal performance when setting standard headers (e.g., `X-Frame-Options: DENY`, `Strict-Transport-Security`).
- **Programmable Interceptions:** Implements a high-performance inline Lua filter pipeline to scan request parameters, strip fingerprint signatures (`sec-ch-ua`), and run deep validation loops over upstream tracking cookies to guarantee browser-side isolation (`HttpOnly`, `SameSite=Strict`, `Secure`).
- **Data Plane Patches:** Implements token-bucket rate limiting dynamically across data plane pathways via custom `EnvoyPatchPolicy` definitions.

---

## 📂 Repository Structure

```text
.
├── envoy-gateway/                    # Child Module: Envoy Infra & Configurations
│   ├── envoy-config-chart/           # Custom Helm Chart managing Gateway API state
│   │   ├── templates/
│   │   │   ├── filters/
│   │   │   │   ├── lua.yaml          # Inline Lua Interceptor Engine
│   │   │   │   └── security.yaml     # ClientTrafficPolicy Definitions
│   │   │   ├── policies/
│   │   │   │   └── ratelimit.yaml    # EnvoyPatchPolicy Data Plane Patches
│   │   │   └── routes/
│   │   │       └── services.yml      # Dynamic Multi-Route Manifest Loop (Path-only)
│   │   ├── Chart.yaml
│   │   └── values.yaml
│   ├── main.tf                       # Module Specific Resources (Helm Releases)
│   ├── variables.tf
│   └── tls.tf                        # Cryptographic Certificate Automation
├── utils/                            # Utility and helper configurations
│   └── mock-backend.yaml             # test services used for routing smoke-testing
├── .gitignore                        # Protection filters for tfstate & secret keys
├── env-values.yaml                   # Global application & environment inputs
├── main.tf                           # Root entrypoint (Providers & Native YAML Decoder)
└── README.md                         # Orchestrator documentation & deployment steps

```

---

## 🚦 Prerequisites

Before executing the initialization phase, verify your local workspace contains the following binaries:

* **Minikube** (or alternative Kubernetes cluster engine v1.26+)
* **Terraform** v1.3.0+
* **Helm** v3.8.0+
* **kubectl** & **curl**

Ensure your local cluster environment context is running cleanly:

```bash
minikube start --driver=docker

```

---

## 🚀 Deployment Steps

### 1. Provision Infrastructure & Control Plane

Initialize the project directory to acquire the necessary provider binaries, then apply the architecture to your cluster state:

```bash
terraform init
terraform apply

```

*(Confirm the deployment map lifecycle step by entering `yes` when prompted).*

### 2. Launch Local Port-Forward Bridge

Because Envoy provisions an internal `ClusterIP` topology by default in local dev environments, bridge the proxy boundary to your loopback adapter:

```bash
kubectl port-forward svc/main-gateway-envoy 8443:443 -n routing

```

*(Keep this terminal session running to preserve the data link).*

### 3. Setup Smoke Test Target

Deploy the testing upstream application to act as the traffic receiver inside the cluster boundary:

```bash
kubectl apply -f utils/mock-backend.yaml

```

---

## 🧪 Verification & Testing Framework

Open a clean terminal session to fire verification requests through the edge tunnel.

### Test A: Standard Egress Routing & Policy Injections

Verify that legitimate requests successfully hit the backend application container while receiving global security headers at the client layer:

```bash
curl -ik -H "Host: https://www.example.com" https://localhost:8443/service1

```

#### Expected Response Proof:

* **Status:** `HTTP/2 404 Not Found` (Returned directly by the upstream `nginx` server since no static directory exists for `/service1`).
* **Headers:** Check for the presence of your custom hardened headers:
```http
server: nginx/1.31.1
x-frame-options: DENY
strict-transport-security: max-age=31536000; includeSubDomains

```



### Test B: Edge WAF Short-Circuit Interception

Verify that the programmatic Lua interceptor blocks known vulnerability parameters prior to hit-routing the application cluster space:

```bash
curl -ik -H "Host: https://www.example.com" 'https://localhost:8443/service1?param=test_wad1'

```

#### Expected Response Proof:

* **Status:** `HTTP/2 302 Found`
* **Location Redirect:** `/ROOT/error404.html`
* **Isolation Verification:** Note the immediate structural omission of the `server: nginx` header. This confirms the edge proxy severed the execution cycle before hitting your backend pods!

---

## 🧹 Cleanup Procedures

To destroy all cluster objects, routes, generated secret structures, namespaces, and charts safely without affecting default context frameworks, run:

```bash
kubectl delete -f utils/mock-backend.yaml
terraform destroy

```
