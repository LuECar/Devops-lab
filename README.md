# DevOps Lab: GitHub Actions → GHCR → Argo CD → Kubernetes

[![CI/CD](https://github.com/LuECar/Devops-lab/actions/workflows/ci-cd.yml/badge.svg)](https://github.com/LuECar/Devops-lab/actions/workflows/ci-cd.yml)

An end-to-end delivery platform for a small Node.js service. It covers the full path from commit to a running workload on Kubernetes: CI with security gates, container publishing, infrastructure-as-code, configuration management, and pull-based GitOps deployment.

| Area | Tooling |
|---|---|
| CI/CD | GitHub Actions (plus equivalent GitLab CI, Azure Pipelines and Jenkins definitions) |
| GitOps / CD | Argo CD with automated sync, pruning and self-heal |
| Containers | Multi-stage Docker build, non-root, read-only root filesystem, GHCR |
| Kubernetes | Kustomize base + overlays, probes, resource limits, HPA, Pod Security "restricted" |
| Infrastructure as code | Terraform (kind cluster + Argo CD via Helm) |
| Configuration management | Ansible (provisions an Ubuntu host with Docker, Terraform, kubectl, kind, Helm) |
| DevSecOps | Trivy (dependencies, secrets, IaC misconfig, image scan), SARIF to GitHub Security, npm audit, SBOM + provenance |

## How it works

```mermaid
flowchart LR
    dev[Developer] -->|PR| gh[GitHub]
    gh --> ci{{GitHub Actions}}
    ci --> t[Unit tests + coverage gate]
    ci --> iac[terraform validate · kubeconform · ansible syntax]
    ci --> sec[Trivy: deps · secrets · misconfig]
    t & iac & sec --> build[Build image → Trivy image gate → smoke test]
    build -->|merge to main| ghcr[(GHCR)]
    build -->|bump tag in k8s/overlays/dev| git[(Git: desired state)]
    git -->|pull & sync| argo[Argo CD]
    argo --> k8s[Kubernetes cluster]
    ghcr -.image pull.-> k8s
```

1. **Pull request:** tests (80% line-coverage gate), Terraform fmt/validate, Kubernetes schema validation, Ansible syntax check, Trivy filesystem scan, image build, Trivy image scan, and a container smoke test. Nothing is pushed.
2. **Merge to `main`:** the image is pushed to GHCR as `sha-<commit>` and `latest`, with SBOM and provenance attestations.
3. **GitOps promotion:** the pipeline commits the new tag to `k8s/overlays/dev/kustomization.yaml`. Argo CD detects the commit and syncs the cluster. CI never holds cluster credentials.
4. **Rollback** = `git revert` of the promotion commit. Argo CD syncs back to the previous version.

## Repository layout

```
.github/workflows/ci-cd.yml   GitHub Actions pipeline
src/, server.js, test/        Express service + Jest/Supertest tests
Dockerfile                    Multi-stage, non-root image with healthcheck
k8s/base/                     Deployment, Service, HPA
k8s/overlays/dev/             Namespace (PSS restricted) + image tag managed by CI
argocd/application.yaml       Argo CD Application (for manual install)
terraform/                    kind cluster + Argo CD + Application via Helm
ansible/                      Workstation/VM provisioning playbook
.gitlab-ci.yml, azure-pipelines.yml, Jenkinsfile   Same pipeline on other CI platforms
.trivyignore                  Documented, reviewed scanner exceptions
```

## Run it locally

**Prerequisites:** an Ubuntu machine, VM, or WSL2. The Ansible playbook installs everything else.

```bash
# 1. Install the toolchain (Docker, Terraform, kubectl, kind, Helm)
sudo apt-get install -y pipx && pipx install ansible-core
ansible-playbook -i ansible/inventory.ini ansible/playbook.yml --ask-become-pass
# log out/in once so your user picks up the docker group

# 2. Create the cluster and install Argo CD + the app
cd terraform
terraform init
terraform plan -out tfplan
terraform apply tfplan
terraform output next_steps     # port-forward + admin password commands

# 3. Watch Argo CD deploy the app
export KUBECONFIG=~/.kube/devops-lab.config
kubectl -n argocd get applications
kubectl -n devops-lab-dev get pods
kubectl -n devops-lab-dev port-forward svc/devops-lab 3000:80
curl localhost:3000/healthz

# Tear down
terraform destroy
```

Run the app without Kubernetes:

```bash
npm ci && npm test
npm start                       # http://localhost:3000
```

> The GHCR package must be **public** (GitHub → Packages → devops → Package settings) so the cluster can pull it without credentials. For a private image, add an `imagePullSecret`.

## Design decisions

- **Pull-based GitOps instead of `kubectl apply` from CI.** The cluster pulls its desired state from Git, so CI needs no cluster credentials. Every deployment is an auditable commit, `selfHeal` reverts manual drift, and rollback is a `git revert`.
- **Security gates fail the build.** CRITICAL/HIGH vulnerabilities, leaked secrets, or IaC misconfigurations stop the pipeline before an image is published. Findings also go to the GitHub Security tab as SARIF. Exceptions live in `.trivyignore` with a written justification, not as silent skips.
- **Least-privilege everywhere.** The workflow defaults to `contents: read`; only the jobs that need it get `packages: write`, `security-events: write`, or `contents: write`. Third-party actions are pinned to a commit SHA. Containers run as non-root with a read-only root filesystem, dropped capabilities, and the RuntimeDefault seccomp profile. The namespace enforces the Pod Security "restricted" standard.
- **Zero-downtime rollouts.** `maxUnavailable: 0`, readiness/liveness probes, and graceful `SIGTERM` handling in the app keep requests from being dropped during updates.
- **Environment-agnostic infrastructure.** kind keeps the lab free and local. Swapping `kind_cluster` for an EKS/AKS module (or targeting an on-prem/OpenShift cluster) leaves the Helm, Argo CD and manifest layers unchanged. Production would add a remote Terraform backend with state locking (see `versions.tf`).
- **Tool-agnostic pipelines.** The same test → build → scan flow is defined for GitHub Actions, GitLab CI, Azure Pipelines and Jenkins.

## Possible next steps

- Add `staging`/`prod` overlays with promotion by pull request and required reviewers
- Sign images with cosign and verify signatures with a Kyverno admission policy
- Add Prometheus metrics and Argo Rollouts canary analysis
- Use Argo CD Image Updater instead of the CI tag-bump commit
