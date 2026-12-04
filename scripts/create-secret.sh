#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-andes-prod}"
SECRET_NAME="${SECRET_NAME:-db-credentials}"

if command -v openssl >/dev/null 2>&1; then
  PASSWORD="$(openssl rand -base64 24 | tr -d '\n' | tr '/+' '_-' | tr -d '=')"
else
  PASSWORD="$(head -c 32 /dev/urandom | base64 | tr -d '\n' | tr '/+' '_-' | tr -d '=')"
fi

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl create secret generic "$SECRET_NAME" \
  --namespace "$NAMESPACE" \
  --from-literal=password="$PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null

echo "Secret '$SECRET_NAME' creado/actualizado en el namespace '$NAMESPACE'."
echo "La contraseña no se imprime. Recupérala con:"
echo "  kubectl -n $NAMESPACE get secret $SECRET_NAME -o jsonpath='{.data.password}' | base64 -d"
echo "Si Postgres ya inicializó su volumen, cambiar el Secret NO cambia la clave de la base."
