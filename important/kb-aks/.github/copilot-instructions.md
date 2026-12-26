# Copilot instructions

## Repository layout

- `src/product-service` and `src/price-service` are separate Go modules.
- `devops/demo-chart` is the AKS/HTTPS Helm chart; `devops/demo-chart-nossl` is the local Kind chart.
- `devops/aks/terraform/profiles/{dev,prod}` contain environment-specific Terraform entry points. Shared AKS/Azure/AWS resources are in `devops/aks/terraform/infra`.
- `devops/aks/services` installs or removes shared cluster components and the application Helm release.
- Azure Pipelines is the primary deployment pipeline. `.gitlab-ci.yml` contains a separate, older GitLab pipeline.

## Build, test, and lint

Run Go commands from the service directory. Each service has an independent `go.mod`.

```powershell
cd src\product-service
go test ./...
cd ..\price-service
go test ./...
```

Run one product-service test or test suite:

```powershell
cd src\product-service
go test ./... -run TestRunning
go test ./product/service -run TestGetById
go test ./... -run 'Test(GetAllProduct|GetProductById)'
```

The price service currently has no test files.

Build or run a service directly:

```powershell
cd src\product-service
go run .

cd src\price-service
go run .
```

Ports are fixed in `main`: product listens on `8181`; price listens on `8282`.

Build Docker images from each service directory:

```powershell
docker build -t demo-product-api:latest -f Dockerfile src\product-service
docker build -t demo-price-api:latest -f Dockerfile src\price-service
```

The Dockerfiles use multi-stage builds, CGO disabled, release Gin mode, and a non-root runtime user.

There is no repository-specific Go linter. Before committing Go changes, use:

```powershell
gofmt -w .
go vet ./...
```

Run those commands in the relevant service module, not at the repository root.

Terraform formatting:

```powershell
terraform fmt -check -recursive devops\aks\terraform
```

Format Terraform with `terraform fmt -recursive devops\aks\terraform` when the check reports files.

Lint Helm charts with their environment values file:

```powershell
helm lint devops\demo-chart -f devops\demo-chart\values_aks_dev.yaml
helm lint devops\demo-chart -f devops\demo-chart\values_aks_prod.yaml
helm lint devops\demo-chart-nossl -f devops\demo-chart-nossl\values_dev.yaml
```

Azure infrastructure can be validated from an environment profile:

```powershell
cd devops\aks\terraform\profiles\dev
terraform init -reconfigure
terraform plan

cd ..\prod
terraform init -reconfigure
terraform plan
```

## Architecture

The two APIs use the same layered pattern:

`Gin route -> service -> data service interface -> in-memory repository`

- `*Api.go` initializes dependencies, registers Gin routes and middleware, and starts the web/microservice wrapper.
- `*/service` contains Gin handlers and the service implementation.
- `*/repo` defines the data-service interface and supplies the in-memory implementation.
- `di/wire.go` describes Google Wire providers; `di/wire_gen.go` is generated and must match the provider graph.
- `micro.StartApp` provides the shared application startup and mesh/registry integration.

There is no database in the demo. Product and price records are seeded and returned by the in-memory repositories.

The charts deploy both applications from one application list. HPA, resource quota, service account/RBAC, ConfigMaps, Secrets, Services, Deployments, and ingress are rendered by `templates/everything.yaml`.

AKS infrastructure creates the cluster and supporting Azure/AWS resources. Terraform uses an environment profile plus the shared `infra` module. The Helm deployment then installs:

1. NGINX ingress and the Azure load-balancer configuration.
2. Consul service discovery.
3. cert-manager.
4. The application chart.

Kind deployment is a separate local path: it creates a cluster, installs ingress-nginx and metrics-server, builds images locally, loads them into Kind, and deploys `demo-chart-nossl`.

## Repository conventions

- Keep the product and price modules independent; do not merge their `go.mod` files or import across modules.
- Preserve the `repo` interface plus in-memory implementation pattern when adding data access.
- Wire generated dependencies. Edit `di/wire.go`, then regenerate from that `di` directory:

```powershell
cd src\product-service\di
go generate

cd ..\..\price-service\di
go generate
```

Do not hand-edit `wire_gen.go` unless the generated output needs a targeted repair. It is also generated from a different build-tag mode than `wire.go`.

- Route and model names should match the existing API surface:
  - Product: `/status`, `/products/`, `/products/:id`, `/products/slow`
  - Price: `/status`, `/price/:id`, `/price/:id/latest`, `/price/slow`
- Both APIs currently register `InitialMockRegistry()` instead of AWS-backed registry setup. Keep this explicit mock path unless the task intentionally changes service discovery.
- Chart values contain placeholder values for AWS credentials and image tags (`awsKeyIdPlaceHolder`, `awsSecretKeyPlaceHolder`, `imageVersion`). Deployment scripts replace these placeholders in temporary copies or release values; do not commit real credentials.
- Use `dev` and `prod` as the accepted environment arguments for the AKS scripts. The app name defaults to `demo`, and namespace names use `${app}ns`.
- When changing an AKS chart value, verify both `values_aks_dev.yaml` and `values_aks_prod.yaml`. When changing local chart behavior, update `demo-chart-nossl/values_dev.yaml` as needed.
- The local Kind script is environment-specific and expects `d:/code/config.sh` to supply AWS credentials and, optionally, `ACR`. The AKS `install.sh` also expects that config file.
- Azure Pipelines tests use Go 1.19.3 and run `go test ./...` in each service module. Docker, Terraform, Helm, AKS, and AWS CLI tooling are required for deployment work.
