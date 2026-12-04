#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
python "$DIR/build-pdf.py" \
  --input "${DIR}/informe.md" \
  --output "${DIR}/informe.pdf"

echo "Listo: ${DIR}/informe.pdf"
echo "Antes de entregar, reemplaza las evidencias pendientes en docs/evidencias/."
