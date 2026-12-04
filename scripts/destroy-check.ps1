param(
  [switch]$AutoApprove,
  [string]$Region = "us-east-1"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$infra = Join-Path $root "infra"

$cluster = ""
try { $cluster = (terraform -chdir=$infra output -raw cluster_name).Trim() } catch { }

Write-Host "==> terraform destroy" -ForegroundColor Cyan
$tfArgs = @("-chdir=$infra", "destroy")
if ($AutoApprove) { $tfArgs += "-auto-approve" }
terraform @tfArgs
if ($LASTEXITCODE -ne 0) { throw "terraform destroy falló." }

Write-Host ""
Write-Host "==> Verificación de recursos huérfanos" -ForegroundColor Cyan

Write-Host "`nALB / NLB:" -ForegroundColor Yellow
aws elbv2 describe-load-balancers --region $Region --query "LoadBalancers[].[LoadBalancerName,State.Code]" --output table

Write-Host "`nNAT Gateways disponibles:" -ForegroundColor Yellow
aws ec2 describe-nat-gateways --region $Region --filter "Name=state,Values=available" --query "NatGateways[].[NatGatewayId,State]" --output table

Write-Host "`nVolúmenes EBS disponibles:" -ForegroundColor Yellow
aws ec2 describe-volumes --region $Region --filter "Name=status,Values=available" --query "Volumes[].[VolumeId,Size,State]" --output table

Write-Host "`nRepositorios ECR:" -ForegroundColor Yellow
aws ecr describe-repositories --region $Region --query "repositories[].repositoryName" --output table

if ($cluster) {
  Write-Host "`nLog groups de EKS ($cluster):" -ForegroundColor Yellow
  aws logs describe-log-groups --region $Region --log-group-name-prefix "/aws/eks/$cluster" --query "logGroups[].logGroupName" --output table
}

Write-Host ""
Write-Host "Si queda un ALB, espera 5 minutos (el controlador lo borra de forma asíncrona) y vuelve a ejecutar terraform destroy." -ForegroundColor Yellow
Write-Host "Si quedan volúmenes EBS huérfanos, bórralos a mano solo después de confirmar que no pertenecen a otro proyecto." -ForegroundColor Yellow
