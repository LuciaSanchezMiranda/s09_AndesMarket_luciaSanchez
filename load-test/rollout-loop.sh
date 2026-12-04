#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://localhost:18080}"
DURATION="${2:-300}"
SLEEP="${3:-0.5}"

errors=0
requests=0
end=$((SECONDS + DURATION))

echo "==> Bucle de curl contra $BASE_URL/api/products durante $DURATION s"
echo "    Ejecuta el rollout en otra terminal y observa que no haya errores."

while [ "$SECONDS" -lt "$end" ]; do
  requests=$((requests + 1))
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$BASE_URL/api/products" || echo 000)"
  if [ "$code" != "200" ]; then
    errors=$((errors + 1))
    echo "HTTP $code"
  else
    printf "."
  fi
  sleep "$SLEEP"
done

echo ""
echo "Peticiones: $requests | Errores: $errors"
if [ "$errors" -gt 0 ]; then
  echo "Hubo errores; revisa readiness, endpoints y el rollout." >&2
  exit 1
fi
echo "Sin cortes: todas las peticiones respondieron 200."
