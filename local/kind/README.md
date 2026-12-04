# Práctica local con kind (gratis)

Esta carpeta permite validar los manifiestos **antes** de crear recursos en AWS.
Usa un clúster kind de 3 nodos, ingress-nginx y metrics-server.

## Requisitos

- Docker Desktop encendido.
- `kind`, `kubectl`, `helm` y `docker` en el PATH.

## Levantar

Desde la raíz del repositorio:

```powershell
.\local\kind\up.ps1
```

El script:

1. Crea el clúster `andes-local`.
2. Instala ingress-nginx y metrics-server.
3. Construye `andes-market-api:local` y `andes-market-frontend:local`.
4. Carga las imágenes en kind.
5. Crea el Secret `db-credentials` en `andes-prod`.
6. Aplica el overlay `k8s/overlays/local` (StorageClass `standard`, Ingress `nginx`).
7. Espera a que Postgres, API y frontend estén listos.

Abre **http://localhost:18080**. El script comprueba los puertos y, si están
ocupados, elige el siguiente libre; al final imprime la URL exacta. También
puedes fijarlos con `.\local\kind\up.ps1 -HttpPort 18090 -HttpsPort 18453`.

## Verificar

```powershell
kubectl -n andes-prod get all
kubectl -n andes-prod get hpa,pvc,ingress
kubectl -n andes-prod logs deployment/api --tail=50
```

Prueba la API:

```powershell
Invoke-RestMethod http://localhost:18080/api/products
Invoke-RestMethod -Method Post -Uri http://localhost:18080/api/products `
  -ContentType "application/json" `
  -Body '{"name":"Café de Chanchamayo","description":"1 kg","price":38.90}'
```

## Prueba de carga y HPA

```powershell
kubectl -n andes-prod get hpa api -w
```

En otra terminal, con k6 instalado:

```powershell
$env:BASE_URL = "http://localhost:18080"
k6 run load-test/products.js
```

## Eliminar

```powershell
.\local\kind\down.ps1
```
