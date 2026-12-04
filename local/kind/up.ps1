param(
  [string]$ClusterName = "andes-local",
  [int]$HttpPort = 18080,
  [int]$HttpsPort = 18443
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

function Assert-LastExitCode([string]$Message) {
  if ($LASTEXITCODE -ne 0) {
    throw $Message
  }
}

function Test-PortFree([int]$Port) {
  $listener = $null
  try {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
    $listener.Start()
    return $true
  } catch {
    return $false
  } finally {
    if ($listener) { $listener.Stop() }
  }
}

# Busca puertos libres para no chocar con Docker Compose u otras prácticas.
while (-not (Test-PortFree $HttpPort)) { $HttpPort++ }
while (-not (Test-PortFree $HttpsPort) -or $HttpsPort -eq $HttpPort) { $HttpsPort++ }

$configSource = Join-Path $PSScriptRoot "kind-config.yaml"
$configPath = Join-Path $env:TEMP ("andes-kind-" + $ClusterName + ".yaml")
(Get-Content $configSource -Raw) `
  -replace 'hostPort: 8080', "hostPort: $HttpPort" `
  -replace 'hostPort: 8443', "hostPort: $HttpsPort" |
  Set-Content -Path $configPath -Encoding utf8

Write-Host "==> Creando clúster kind '$ClusterName' (3 nodos)" -ForegroundColor Cyan
kind create cluster --name $ClusterName --config $configPath
Assert-LastExitCode "kind no pudo crear el clúster. Revisa que Docker Desktop esté encendido."

Write-Host "==> Usando el contexto kind-$ClusterName" -ForegroundColor Cyan
kubectl config use-context "kind-$ClusterName" | Out-Null
Assert-LastExitCode "No se pudo cambiar al contexto kind-$ClusterName."

Write-Host "==> Instalando ingress-nginx para kind" -ForegroundColor Cyan
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
Assert-LastExitCode "No se pudo aplicar ingress-nginx."
kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=240s
Assert-LastExitCode "ingress-nginx no quedó listo a tiempo."

Write-Host "==> Instalando metrics-server (necesario para el HPA)" -ForegroundColor Cyan
$helm = Get-Command helm -ErrorAction SilentlyContinue
if ($helm) {
  helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ 2>$null | Out-Null
  helm repo update | Out-Null
  helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --version 3.14.0 --set "args={--kubelet-insecure-tls}" --wait
  Assert-LastExitCode "metrics-server no se pudo instalar."
} else {
  Write-Warning "Helm no está instalado. El HPA quedará sin métricas hasta que instales metrics-server."
}

Write-Host "==> Construyendo imágenes locales" -ForegroundColor Cyan
docker build -t andes-market-api:local (Join-Path $root "apps/api")
Assert-LastExitCode "Falló el build de la API."
docker build -t andes-market-frontend:local (Join-Path $root "apps/frontend")
Assert-LastExitCode "Falló el build del frontend."
kind load docker-image andes-market-api:local --name $ClusterName
Assert-LastExitCode "No se pudo cargar la imagen de la API en kind."
kind load docker-image andes-market-frontend:local --name $ClusterName
Assert-LastExitCode "No se pudo cargar la imagen del frontend en kind."

Write-Host "==> Creando Secret de base de datos" -ForegroundColor Cyan
& (Join-Path $root "scripts/create-secret.ps1")
Assert-LastExitCode "No se pudo crear el Secret db-credentials."

Write-Host "==> Desplegando overlay local" -ForegroundColor Cyan
kubectl apply -k (Join-Path $root "k8s/overlays/local")
Assert-LastExitCode "No se pudieron aplicar los manifiestos locales."
kubectl -n andes-prod rollout status statefulset/postgres --timeout=300s
Assert-LastExitCode "PostgreSQL no quedó listo."
kubectl -n andes-prod rollout status deployment/api --timeout=300s
Assert-LastExitCode "La API no quedó lista."
kubectl -n andes-prod rollout status deployment/frontend --timeout=300s
Assert-LastExitCode "El frontend no quedó listo."

Write-Host ""
Write-Host "Listo. Abre http://localhost:$HttpPort" -ForegroundColor Green
kubectl -n andes-prod get pods,hpa,ingress
