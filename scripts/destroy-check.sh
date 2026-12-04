#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REGION="${AWS_REGION:-us-east-1}"
CLUSTER=""
if terraform -chdir="$ROOT/infra" output -raw cluster_name >/dev/null 2>&1; then
  CLUSTER="$(terraform -chdir="$ROOT/infra" output -raw cluster_name)"
fi

echo "==> terraform destroy"
terraform -chdir="$ROOT/infra" destroy "$@"

echo ""
echo "==> Verificación de recursos huérfanos"

echo ""
echo "ALB / NLB:"
aws elbv2 describe-load-balancers --region "$REGION" --query "LoadBalancers[].[LoadBalancerName,State.Code]" --output table

echo ""
echo "NAT Gateways disponibles:"
aws ec2 describe-nat-gateways --region "$REGION" --filter "Name=state,Values=available" --query "NatGateways[].[NatGatewayId,State]" --output table

echo ""
echo "Volúmenes EBS disponibles:"
aws ec2 describe-volumes --region "$REGION" --filter "Name=status,Values=available" --query "Volumes[].[VolumeId,Size,State]" --output table

echo ""
echo "Repositorios ECR:"
aws ecr describe-repositories --region "$REGION" --query "repositories[].repositoryName" --output table

if [[ -n "$CLUSTER" ]]; then
  echo ""
  echo "Log groups de EKS ($CLUSTER):"
  aws logs describe-log-groups --region "$REGION" --log-group-name-prefix "/aws/eks/$CLUSTER" --query "logGroups[].logGroupName" --output table
fi

echo ""
echo "Si queda un ALB, espera 5 minutos (el controlador lo borra de forma asíncrona) y vuelve a ejecutar terraform destroy."
echo "Si quedan volúmenes EBS huérfanos, bórralos a mano solo después de confirmar que no pertenecen a otro proyecto."
