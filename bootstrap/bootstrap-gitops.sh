#!/usr/bin/env bash
set -euo pipefail

# Applies the AppProject and Applications so Argo CD starts reconciling from Git.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARGO_DIR="${REPO_ROOT}/gitops/argocd"

command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required" >&2; exit 1; }

echo "==> Applying Argo CD project and applications from ${ARGO_DIR}"
kubectl apply -k "${ARGO_DIR}"

echo "==> Done. Watch sync status with:"
echo "    kubectl -n argocd get applications"
