param(
  [string]$InputFile = (Join-Path $PSScriptRoot "informe.md"),
  [string]$OutputFile = (Join-Path $PSScriptRoot "informe.pdf")
)

$ErrorActionPreference = "Stop"

$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) {
  throw "Python no está instalado o no está en el PATH."
}

Write-Host "==> Generando informe PDF" -ForegroundColor Cyan
python (Join-Path $PSScriptRoot "build-pdf.py") --input $InputFile --output $OutputFile
if ($LASTEXITCODE -ne 0) {
  throw "Falló la generación del PDF."
}

Write-Host "Listo: $OutputFile" -ForegroundColor Green
Write-Host "Antes de entregar, reemplaza las evidencias pendientes en docs/evidencias/." -ForegroundColor Yellow
