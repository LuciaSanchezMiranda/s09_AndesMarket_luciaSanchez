param(
  [string]$Tag = "v1.0.0",
  [string]$ApiTag = "",
  [string]$FrontendTag = "",
  [string]$Region = "us-east-1",
  [string]$ApiVersion = ""
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

if (-not $ApiTag) { $ApiTag = $Tag }
if (-not $FrontendTag) { $FrontendTag = $Tag }
if (-not $ApiVersion) { $ApiVersion = $ApiTag }

$infra = Join-Path $root "infra"
$registry = (terraform -chdir=$infra output -raw ecr_registry).Trim()
$apiRepo = (terraform -chdir=$infra output -raw api_ecr_repository_url).Trim()
$frontendRepo = (terraform -chdir=$infra output -raw frontend_ecr_repository_url).Trim()

Write-Host "==> Login en ECR ($registry)" -ForegroundColor Cyan
aws ecr get-login-password --region $Region | docker login --username AWS --password-stdin $registry | Out-Null

Write-Host "==> Build y push API $ApiTag" -ForegroundColor Cyan
docker build --build-arg "APP_VERSION=$ApiVersion" -t "${apiRepo}:${ApiTag}" (Join-Path $root "apps/api")
docker push "${apiRepo}:${ApiTag}"

Write-Host "==> Build y push frontend $FrontendTag" -ForegroundColor Cyan
docker build -t "${frontendRepo}:${FrontendTag}" (Join-Path $root "apps/frontend")
docker push "${frontendRepo}:${FrontendTag}"

Write-Host ""
Write-Host "Imágenes publicadas:" -ForegroundColor Green
Write-Host "  ${apiRepo}:${ApiTag}"
Write-Host "  ${frontendRepo}:${FrontendTag}"
Write-Host ""
Write-Host "Despliega con:" -ForegroundColor Yellow
Write-Host "  .\scripts\deploy.ps1 -ApiTag $ApiTag -FrontendTag $FrontendTag"
