param(
  [string]$BaseUrl = "",
  [string]$Namespace = "andes-prod"
)

$ErrorActionPreference = "Stop"

if (-not $BaseUrl) {
  $alb = (kubectl -n $Namespace get ingress andes-market -o jsonpath="{.status.loadBalancer.ingress[0].hostname}").Trim()
  if (-not $alb) {
    throw "El Ingress aún no tiene hostname de ALB. Espera unos minutos y revisa: kubectl -n $Namespace describe ingress andes-market"
  }
  $BaseUrl = "http://$alb"
}

Write-Host "==> Probando $BaseUrl" -ForegroundColor Cyan

$health = Invoke-RestMethod -Uri "$BaseUrl/health" -TimeoutSec 15
Write-Host "GET /health -> $($health | ConvertTo-Json -Compress)"

$version = Invoke-RestMethod -Uri "$BaseUrl/api/version" -TimeoutSec 15
Write-Host "GET /api/version -> $($version | ConvertTo-Json -Compress)"

$before = @(Invoke-RestMethod -Uri "$BaseUrl/api/products" -TimeoutSec 15)
Write-Host "GET /api/products -> $($before.Count) producto(s)"

$body = @{
  name        = "Producto de prueba $(Get-Date -Format 'HHmmss')"
  description = "Verificación automática S09 AP7"
  price       = 19.90
} | ConvertTo-Json

$created = Invoke-RestMethod -Method Post -Uri "$BaseUrl/api/products" -ContentType "application/json" -Body $body -TimeoutSec 15
Write-Host "POST /api/products -> id=$($created.id) name=$($created.name)"

$after = @(Invoke-RestMethod -Uri "$BaseUrl/api/products" -TimeoutSec 15)
Write-Host "GET /api/products -> $($after.Count) producto(s)"

if ($after.Count -le $before.Count) {
  throw "El producto no apareció en la lista; revisa la base de datos."
}

Write-Host ""
kubectl -n $Namespace get hpa
kubectl -n $Namespace get pods
Write-Host "Smoke test OK." -ForegroundColor Green
