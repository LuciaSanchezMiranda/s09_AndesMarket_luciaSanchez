#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAG="${1:-v1.0.0}"
API_TAG="${2:-$TAG}"
FRONTEND_TAG="${3:-$TAG}"
REGION="${AWS_REGION:-us-east-1}"
API_VERSION="${API_VERSION:-$API_TAG}"

REGISTRY="$(terraform -chdir="$ROOT/infra" output -raw ecr_registry)"
API_REPO="$(terraform -chdir="$ROOT/infra" output -raw api_ecr_repository_url)"
FRONTEND_REPO="$(terraform -chdir="$ROOT/infra" output -raw frontend_ecr_repository_url)"

echo "==> Login en ECR ($REGISTRY)"
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY" >/dev/null

echo "==> Build y push API $API_TAG"
docker build --build-arg "APP_VERSION=$API_VERSION" -t "$API_REPO:$API_TAG" "$ROOT/apps/api"
docker push "$API_REPO:$API_TAG"

echo "==> Build y push frontend $FRONTEND_TAG"
docker build -t "$FRONTEND_REPO:$FRONTEND_TAG" "$ROOT/apps/frontend"
docker push "$FRONTEND_REPO:$FRONTEND_TAG"

echo ""
echo "Imágenes publicadas:"
echo "  $API_REPO:$API_TAG"
echo "  $FRONTEND_REPO:$FRONTEND_TAG"
echo ""
echo "Despliega con:"
echo "  ./scripts/deploy.sh $API_TAG $API_TAG $FRONTEND_TAG"
