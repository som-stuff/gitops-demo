# GitOps Demo — ADO Pipelines + Helm + Argo CD

A complete, self-contained project that deploys a containerized app to Kubernetes
using **Azure DevOps (ADO) pipelines** for CI, **Helm** for packaging, and
**Argo CD** for GitOps continuous delivery.

## How it works

```
        ┌──────────────────────── Azure DevOps Pipeline ────────────────────────┐
        │                                                                       │
 push   │  1. go vet / go test / go build                                       │
───────▶│  2. docker build & push  ──▶  Container Registry (ACR)                │
 to main│  3. yq: set image.tag in gitops/.../values-dev.yaml                   │
        │  4. git commit & push back to this repo                               │
        └───────────────────────────────────────────────────────────────────────┘
                                         │
                                         ▼
                         Git repository (desired state)
                                         │
                                         ▼  watches & reconciles
        ┌──────────────────────────── Argo CD ───────────────────────────────┐
        │  Application (dev)  ──▶ Helm chart + values-dev.yaml  ──▶ Namespace │
        │  Application (prod) ──▶ Helm chart + values-prod.yaml ──▶ Namespace │
        └─────────────────────────────────────────────────────────────────────┘
                                         │
                                         ▼
                                 Kubernetes cluster
```

- The **pipeline never runs `helm`/`kubectl` against the cluster**. It only
  builds the image and updates the image tag in Git.
- **Argo CD owns the cluster state.** It watches the Git repo and syncs the
  Helm chart for each environment. Git is the single source of truth.

## Repository layout

```
.
├── app/                              # Sample Go HTTP service
│   ├── Dockerfile                    # Multi-stage, distroless, non-root
│   ├── go.mod
│   ├── main.go                       # /, /healthz, /readyz
│   └── main_test.go
├── azure-pipelines.yml               # CI: build, test, push image, update GitOps
├── scripts/
│   └── update-image-tag.sh           # yq-based image.tag updater
├── gitops/
│   ├── argocd/
│   │   ├── appproject.yaml
│   │   ├── applications/dev.yaml     # Argo CD Application for dev
│   │   ├── applications/prod.yaml    # Argo CD Application for prod
│   │   └── kustomization.yaml
│   └── charts/gitops-demo/           # Helm chart
│       ├── Chart.yaml
│       ├── values.yaml               # Shared defaults
│       ├── values-dev.yaml           # Dev overrides (updated by CI)
│       ├── values-prod.yaml          # Prod overrides
│       └── templates/                # deployment, service, ingress, hpa, ...
├── bootstrap/
│   ├── install-argocd.sh             # Install Argo CD into a cluster
│   └── bootstrap-gitops.sh           # Apply AppProject + Applications
└── Makefile
```

## Prerequisites

- A Kubernetes cluster (AKS, kind, minikube, etc.) and `kubectl` configured.
- An Azure DevOps project and a Git repo hosting this code.
- An Azure Container Registry (or any registry) + an ADO **Docker Registry**
  service connection.
- Locally for verification: `go`, `helm`, `kubectl`, `docker`, `yq`.

## One-time setup

1. **Push this repo** to Azure DevOps (e.g. `https://dev.azure.com/your-org/your-project/_git/gitops-demo`).
2. **Replace placeholders** (search for `your-org` / `yourregistry`):
   - `gitops/argocd/appproject.yaml` → `sourceRepos`
   - `gitops/argocd/applications/dev.yaml` and `prod.yaml` → `repoURL`
   - `gitops/charts/gitops-demo/values.yaml` → `image.repository`
3. **Create the Docker registry service connection** in ADO (Project settings →
   Service connections) named `acr-service-connection` (or change the
   `dockerRegistryServiceConnection` variable in `azure-pipelines.yml`).
4. **Grant the pipeline permission to push to Git.** The `UpdateGitOps` stage
   pushes a commit back. Ensure the build service identity
   (`<project> Build Service (<org>)`) has **Contribute** permission on the repo
   (Repos → Branches → branch security / repo permissions), and keep
   `persistCredentials: true` on the checkout step (already set).
5. **Create the pipeline** in ADO pointing at `azure-pipelines.yml`.
6. **Install Argo CD and register the apps:**
   ```bash
   make install-argocd     # installs Argo CD into the current cluster
   make apply-gitops       # applies AppProject + dev/prod Applications
   ```

After the first successful pipeline run, Argo CD will automatically deploy
`gitops-demo-dev`. Watch it with:

```bash
kubectl -n argocd get applications
kubectl -n gitops-demo-dev get pods,svc,ingress
```

## Pipeline stages

| Stage | What it does |
|-------|--------------|
| `CI` | `go vet`, `go test`, `go build` (runs on PRs too) |
| `BuildPush` | Builds the image and pushes tags `$(Build.BuildId)` and `latest` |
| `UpdateGitOps` | Only on `main`: updates `.image.tag` in `values-dev.yaml` and commits back |

Because the pipeline trigger is scoped to `app/*` and `azure-pipelines.yml`, the
GitOps commit does not re-trigger CI (no infinite loop).

## Promoting to production

Prod is intentionally **not** updated on every build. Options:

- **Manual promotion PR:** open a PR changing `image.tag` in `values-prod.yaml`
  to a tested tag; merging it lets Argo CD sync prod.
- **Separate promotion pipeline:** add a `UpdateGitOps` variant targeting
  `values-prod.yaml` gated behind an ADO **Environment** approval.

Either way, Argo CD syncs exactly what is committed in Git.

## Scaling to a separate GitOps repo

This project keeps app + GitOps in one repo for convenience. To split them:

- Move `gitops/` into its own repository.
- In `azure-pipelines.yml`, replace the in-repo `UpdateGitOps` stage with a
  clone/commit/push to the GitOps repo (using a PAT or service connection).
- Update `repoURL` in the Argo CD `Application` manifests to the GitOps repo.

## Local verification

```bash
make test            # go test ./...
make vet             # go vet ./...
make helm-lint       # helm lint the chart
make helm-dev        # render manifests for dev
make docker-build    # build the image locally
```

## Notes

- The chart ships secure defaults: non-root, read-only root filesystem, dropped
  capabilities, `RuntimeDefault` seccomp, requests/limits, and probes.
- `values-dev.yaml` / `values-prod.yaml` are merged on top of `values.yaml` by
  Argo CD, so env files only override what differs.
