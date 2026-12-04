param(
  [string]$Namespace = "andes-prod",
  [string]$SecretName = "db-credentials"
)

$ErrorActionPreference = "Stop"

# Genera una contraseña aleatoria sin caracteres problemáticos para YAML/URLs.
$bytes = New-Object byte[] 24
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
try {
  $rng.GetBytes($bytes)
} finally {
  $rng.Dispose()
}
$password = [Convert]::ToBase64String($bytes).Replace('+', '-').Replace('/', '_').TrimEnd('=')

kubectl create namespace $Namespace --dry-run=client -o yaml | kubectl apply -f - | Out-Null
kubectl create secret generic $SecretName `
  --namespace $Namespace `
  --from-literal=password=$password `
  --dry-run=client -o yaml | kubectl apply -f - | Out-Null

Write-Host "Secret '$SecretName' creado/actualizado en el namespace '$Namespace'." -ForegroundColor Green
Write-Host "La contraseña no se imprime. Recupérala con:" -ForegroundColor Yellow
Write-Host "  kubectl -n $Namespace get secret $SecretName -o jsonpath='{.data.password}' | ForEach-Object { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }"
Write-Host "Si Postgres ya inicializó su volumen, cambiar el Secret NO cambia la clave de la base." -ForegroundColor Yellow
