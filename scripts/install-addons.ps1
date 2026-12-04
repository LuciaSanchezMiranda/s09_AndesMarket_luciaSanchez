param(
  [string]$ClusterName = "",
  [string]$Region = "us-east-1",
  [string]$AlbRoleArn = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

if (-not $ClusterName) {
  $ClusterName = (terraform -chdir=(Join-Path $root "infra") output -raw cluster_name).Trim()
}
if (-not $AlbRoleArn) {
  $AlbRoleArn = (terraform -chdir=(Join-Path $root "infra") output -raw aws_load_balancer_controller_role_arn).Trim()
}
if (-not $AlbRoleArn) {
  throw "No se pudo obtener aws_load_balancer_controller_role_arn. Ejecuta terraform apply primero."
}

Write-Host "==> Configurando kubectl para $ClusterName ($Region)" -ForegroundColor Cyan
aws eks update-kubeconfig --region $Region --name $ClusterName | Out-Null

Write-Host "==> Repositorios Helm" -ForegroundColor Cyan
helm repo add eks https://aws.github.io/eks-charts 2>$null | Out-Null
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ 2>$null | Out-Null
helm repo update | Out-Null

Write-Host "==> metrics-server" -ForegroundColor Cyan
helm upgrade --install metrics-server metrics-server/metrics-server `
  --namespace kube-system `
  --version 3.14.0 `
  --wait --timeout 10m

Write-Host "==> AWS Load Balancer Controller (IRSA)" -ForegroundColor Cyan
$helmArgs = @(
  "upgrade", "--install", "aws-load-balancer-controller", "eks/aws-load-balancer-controller",
  "--namespace", "kube-system",
  "--version", "3.7.1",
  "--set", "clusterName=$ClusterName",
  "--set", "serviceAccount.create=true",
  "--set", "serviceAccount.name=aws-load-balancer-controller",
  "--set-string", "serviceAccount.annotations.eks\.amazonaws\.com/role-arn=$AlbRoleArn",
  "--wait", "--timeout", "10m"
)
helm @helmArgs

Write-Host "==> Verificando addons" -ForegroundColor Cyan
kubectl rollout status deployment/aws-load-balancer-controller -n kube-system --timeout=300s
kubectl get pods -n kube-system
kubectl top nodes

Write-Host "Addons instalados correctamente." -ForegroundColor Green
