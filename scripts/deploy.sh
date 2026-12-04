#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAG="${1:-v1.0.0}"
API_TAG="${2:-$TAG}"
FRONTEND_TAG="${3:-$TAG}"
NAMESPACE="${NAMESPACE:-andes-prod}"

API_REPO="$(terraform -chdir="$ROOT/infra" output -raw api_ecr_repository_url)"
FRONTEND_REPO="$(terraform -chdir="$ROOT/infra" output -raw frontend_ecr_repository_url)"

if ! kubectl get secret db-credentials -n "$NAMESPACE" >/dev/null 2>&1; then
  echo "==> Creando Secret db-credentials"
  "$ROOT/scripts/create-secret.sh"
fi

RENDER="$(mktemp)"
trap 'rm -f "$RENDER"' EXIT

kubectl kustomize "$ROOT/k8s/base" \
  | sed \
      -e "s|REPLACE_WITH_API_IMAGE|${API_REPO}:${API_TAG}|g" \
      -e "s|REPLACE_WITH_FRONTEND_IMAGE|${FRONTEND_REPO}:${FRONTEND_TAG}|g" \
      -e "s|APP_VERSION: v1.0.0|APP_VERSION: ${API_TAG}|g" \
  > "$RENDER"

echo "==> Aplicando manifiestos (API $API_TAG, frontend $FRONTEND_TAG)"
kubectl apply -f "$RENDER"

echo "==> Esperando rollouts"
kubectl -n "$NAMESPACE" rollout status statefulset/postgres --timeout=300s
kubectl -n "$NAMESPACE" rollout status deployment/api --timeout=300s
kubectl -n "$NAMESPACE" rollout status deployment/frontend --timeout=300s

kubectl -n "$NAMESPACE" get all,hpa,pvc,ingress
echo ""
echo "Cuando el ALB esté Ready, obtén la URL con:"
echo "  kubectl -n $NAMESPACE get ingress andes-market"
