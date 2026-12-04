param(
  [string]$BaseUrl = "http://localhost:18080",
  [int]$DurationSeconds = 300,
  [int]$SleepMilliseconds = 500
)

$ErrorActionPreference = "Stop"
$errors = 0
$requests = 0
$end = (Get-Date).AddSeconds($DurationSeconds)

Write-Host "==> Bucle de curl contra $BaseUrl/api/products durante $DurationSeconds s" -ForegroundColor Cyan
Write-Host "    Ejecuta el rollout en otra terminal y observa que no haya errores." -ForegroundColor Yellow

while ((Get-Date) -lt $end) {
  $requests++
  try {
    $response = Invoke-WebRequest -Uri "$BaseUrl/api/products" -UseBasicParsing -TimeoutSec 5
    if ($response.StatusCode -ne 200) {
      $errors++
      Write-Host "HTTP $($response.StatusCode)" -ForegroundColor Red
    } else {
      Write-Host "." -NoNewline
    }
  } catch {
    $errors++
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
  }
  Start-Sleep -Milliseconds $SleepMilliseconds
}

Write-Host ""
Write-Host "Peticiones: $requests | Errores: $errors"
if ($errors -gt 0) {
  Write-Host "Hubo errores; revisa readiness, endpoints y el rollout." -ForegroundColor Red
  exit 1
}
Write-Host "Sin cortes: todas las peticiones respondieron 200." -ForegroundColor Green
