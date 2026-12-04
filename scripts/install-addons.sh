#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER_NAME="${CLUSTER_NAME:-}"
REGION="${AWS_REGION:-us-east-1}"
ALB_ROLE_ARN="${ALB_ROLE_ARN:-}"

if [[ -z "$CLUSTER_NAME" ]]; then
  CLUSTER_NAME="$(terraform -chdir="$ROOT/infra" output -raw cluster_name)"
fi
if [[ -z "$ALB_ROLE_ARN" ]]; then
  ALB_ROLE_ARN="$(terraform -chdir="$ROOT/infra" output -raw aws_load_balancer_controller_role_arn)"
fi
if [[ -z "$ALB_ROLE_ARN" ]]; then
  echo "No se pudo obtener aws_load_balancer_controller_role_arn. Ejecuta terraform apply primero." >&2
  exit 1
fi

echo "==> Configurando kubectl para $CLUSTER_NAME ($REGION)"
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER_NAME" >/dev/null

echo "==> Repositorios Helm"
helm repo add eks https://aws.github.io/eks-charts >/dev/null 2>&1 || true
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ >/dev/null 2>&1 || true
helm repo update >/dev/null

echo "==> metrics-server"
helm upgrade --install metrics-server metrics-server/metrics-server \
  --namespace kube-system \
  --version 3.14.0 \
  --wait --timeout 10m

echo "==> AWS Load Balancer Controller (IRSA)"
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --version 3.7.1 \
  --set clusterName="$CLUSTER_NAME" \
  --set serviceAccount.create=true \
  --set serviceAccount.name=aws-load-balancer-controller \
  --set-string "serviceAccount.annotations.eks\.amazonaws\.com/role-arn=$ALB_ROLE_ARN" \
  --wait --timeout 10m

echo "==> Verificando addons"
kubectl rollout status deployment/aws-load-balancer-controller -n kube-system --timeout=300s
kubectl get pods -n kube-system
kubectl top nodes

echo "Addons instalados correctamente."
