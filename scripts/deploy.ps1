param(
  [string]$Tag = "v1.0.0",
  [string]$ApiTag = "",
  [string]$FrontendTag = "",
  [string]$Namespace = "andes-prod"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

if (-not $ApiTag) { $ApiTag = $Tag }
if (-not $FrontendTag) { $FrontendTag = $Tag }

$infra = Join-Path $root "infra"
$apiRepo = (terraform -chdir=$infra output -raw api_ecr_repository_url).Trim()
$frontendRepo = (terraform -chdir=$infra output -raw frontend_ecr_repository_url).Trim()

kubectl get secret db-credentials -n $Namespace 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host "==> Creando Secret db-credentials" -ForegroundColor Cyan
  & (Join-Path $PSScriptRoot "create-secret.ps1") -Namespace $Namespace
}

$render = Join-Path $env:TEMP ("andes-k8s-" + [guid]::NewGuid().ToString("N") + ".yaml")

try {
  $manifest = (kubectl kustomize (Join-Path $root "k8s/base")) -join "`n"
  if ($LASTEXITCODE -ne 0 -or -not $manifest) {
    throw "No se pudieron renderizar los manifiestos con kubectl kustomize."
  }

  $manifest = $manifest.Replace("REPLACE_WITH_API_IMAGE", "${apiRepo}:${ApiTag}")
  $manifest = $manifest.Replace("REPLACE_WITH_FRONTEND_IMAGE", "${frontendRepo}:${FrontendTag}")
  # La versión mostrada por /api/version sigue al tag desplegado.
  $manifest = $manifest.Replace("APP_VERSION: v1.0.0", "APP_VERSION: $ApiTag")
  [System.IO.File]::WriteAllText($render, $manifest)

  Write-Host "==> Aplicando manifiestos (API $ApiTag, frontend $FrontendTag)" -ForegroundColor Cyan
  kubectl apply -f $render

  Write-Host "==> Esperando rollouts" -ForegroundColor Cyan
  kubectl -n $Namespace rollout status statefulset/postgres --timeout=300s
  kubectl -n $Namespace rollout status deployment/api --timeout=300s
  kubectl -n $Namespace rollout status deployment/frontend --timeout=300s
} finally {
  Remove-Item -Force $render -ErrorAction SilentlyContinue
}

Write-Host ""
kubectl -n $Namespace get all,hpa,pvc,ingress
Write-Host ""
Write-Host "Cuando el ALB esté Ready, obtén la URL con:" -ForegroundColor Yellow
Write-Host "  kubectl -n $Namespace get ingress andes-market"
