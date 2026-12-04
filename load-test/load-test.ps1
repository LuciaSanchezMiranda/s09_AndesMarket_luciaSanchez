param(
  [string]$BaseUrl = "http://localhost:18080",
  [string]$Script = "products.js"
)

$ErrorActionPreference = "Stop"
$k6 = Get-Command k6 -ErrorAction SilentlyContinue
if (-not $k6) {
  throw "k6 no está instalado. Instálalo con: winget install -e --id Grafana.k6"
}

$env:BASE_URL = $BaseUrl
Write-Host "==> k6 contra $BaseUrl (3 minutos, 30 VUs)" -ForegroundColor Cyan
k6 run (Join-Path $PSScriptRoot $Script)
