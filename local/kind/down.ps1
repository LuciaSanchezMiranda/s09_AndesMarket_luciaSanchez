param(
  [string]$ClusterName = "andes-local"
)

$ErrorActionPreference = "Stop"
Write-Host "==> Eliminando clúster kind '$ClusterName'" -ForegroundColor Cyan
kind delete cluster --name $ClusterName
Write-Host "Listo." -ForegroundColor Green
