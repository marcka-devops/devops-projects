# End-to-End DevOps on AWS: Microservices E-Commerce Platform

A production-style DevOps project built on top of the [OpenTelemetry Astronomy Shop](https://github.com/open-telemetry/opentelemetry-demo): 20+ microservices in Go, Java, .NET, Python, Node.js, Rust and more. It's provisioned with Terraform, runs on Amazon EKS, gets built and tested by GitHub Actions, and is deployed continuously with Argo CD (GitOps).

## Architecture

```text
 Developer ──PR──▶ GitHub ──▶ GitHub Actions CI
                                 │  build + unit test (Go)
                                 │  golangci-lint
                                 │  docker build & push ──▶ Docker Hub
                                 └─ commit new image tag ──▶ kubernetes/productcatalog/deploy.yaml
                                                                     │
                      merge to main                                  │ watches main
                                                                     ▼
 Users ──▶ AWS ALB (Ingress) ──▶ Amazon EKS  ◀──── sync ────  Argo CD
                                 (VPC, private subnets, NAT, managed node group — Terraform)
```

## What I built

| Area | Implementation |
| --- | --- |
| **Containers** | Dockerfiles for each service; full local stack with Docker Compose |
| **Infrastructure as Code** | Terraform modules for VPC (public/private subnets across 3 AZs, NAT gateways) and EKS (cluster, IAM roles, managed node group); remote state in S3 with native lockfile |
| **Kubernetes** | Deployments, Services and ServiceAccount manifests per service; AWS Load Balancer Controller with an ALB Ingress on a custom domain |
| **CI** | [GitHub Actions](.github/workflows/ci.yaml): build, unit tests, golangci-lint, Docker image build/push, automated manifest update |
| **CD / GitOps** | [Argo CD Application](argocd/product-catalog-app.yaml) with automated sync, pruning and self-healing; Git is the single source of truth |

## CI/CD flow

1. A pull request to `main` triggers the CI workflow for the product-catalog service.
2. CI builds and tests the Go code, lints it, and pushes `marckdocker/product-catalog-service:<run_id>` to Docker Hub.
3. CI commits the new image tag into `kubernetes/productcatalog/deploy.yaml` on the PR branch.
4. After the PR merges, Argo CD sees that `main` has changed and rolls the new image out to EKS with no manual `kubectl` step.

## Reproduce it

```bash
# 1. Infrastructure
cd eks/backend && terraform init && terraform apply   # S3 state bucket
cd .. && terraform init && terraform apply             # VPC + EKS
aws eks update-kubeconfig --region us-east-1 --name ecomm-eks-cluster

# 2. Application
kubectl apply -f kubernetes/serviceaccount.yaml
kubectl apply -f kubernetes/complete-deploy.yaml
kubectl apply -f kubernetes/frontendproxy/ingress.yaml   # needs AWS Load Balancer Controller

# 3. Argo CD
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl patch svc argocd-server -n argocd -p '{"spec": {"type": "LoadBalancer"}}'
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
kubectl apply -f argocd/product-catalog-app.yaml
```

## Tech stack

AWS (EKS, VPC, EC2, ALB, IAM, S3) · Terraform · Kubernetes · Docker · GitHub Actions · Argo CD · Helm · OpenTelemetry


## Where it runs

This folder is a copy of the project's working repository, [marck-devops/ultimate-devops-project-demo](https://github.com/marck-devops/ultimate-devops-project-demo). GitHub Actions only runs workflows from the repository root, so the CI pipeline in [.github/workflows/ci.yaml](.github/workflows/ci.yaml) runs there. The Argo CD Application also watches that repository's `main` branch.

## Cost control

The EKS cluster, NAT gateways and load balancers are billed by the hour. Tear everything down when you are finished:

```bash
kubectl delete -f argocd/product-catalog-app.yaml
kubectl delete -f kubernetes/frontendproxy/ingress.yaml   # let the controller delete the ALB first
cd eks && terraform destroy
```

## Credits

The application services come from the [OpenTelemetry Astronomy Shop demo](https://github.com/open-telemetry/opentelemetry-demo) (Apache 2.0, see [LICENSE](LICENSE)). The infrastructure, Kubernetes deployment, CI/CD and GitOps setup are my work.
