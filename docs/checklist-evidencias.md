# Checklist de evidencias · S09 AP7

Este archivo lista todo lo que debes capturar durante la ejecución real en AWS.
El informe referencia 25 archivos; **no todos deben ir dentro del PDF**. Para
respetar el máximo de 12 páginas:

1. Guarda **todas** las capturas en `docs/evidencias/`.
2. Deja como máximo **8 capturas clave en la raíz** de `docs/evidencias/`.
   El generador las añade automáticamente en un anexo compacto.
3. Mueve el resto a `docs/evidencias/completas/` para conservarlas en el
   repositorio sin que se impriman.
4. Regenera el PDF con `.\docs\build-pdf.ps1`. El script avisa si superas 12
   páginas.

Atajo sugerido: usa las 8 capturas marcadas con **★** en la tabla.

> **Nunca** captures contraseñas, el contenido de `db-credentials`, llaves de
> AWS ni el número completo de la cuenta. Tapa esos datos con un recuadro.

## Tabla de evidencias

| # | Archivo | Fase / pregunta | Comando o pantalla | Criterio para que sirva |
|---|---|---|---|---|
| ★ 1 | `fase1-plan.png` | Fase 1 | `terraform plan -out=tfplan` | Resumen con VPC, subredes, NAT y EKS; se lee el total de recursos |
| 2 | `fase1-vpc.png` | Fase 1 | Consola VPC → Subnets | 4 subredes, 2 públicas y 2 privadas, con tags `Proyecto=AP7` |
| ★ 3 | `fase2-nodes.png` | Fase 2 | `kubectl get nodes -o wide` | 2 nodos `Ready` con IP privada, sin IP pública |
| 4 | `fase2-cluster.png` | Fase 2 | Consola EKS → Clusters | Clúster `andes-eks-lucia-sanchez`, versión 1.37, `Active` |
| 5 | `fase3-addons.png` | Fase 3 | `kubectl get pods -n kube-system` | metrics-server, ALB Controller, EBS CSI y CloudWatch en `Running` |
| ★ 6 | `fase3-top.png` | Fase 3 | `kubectl top nodes`; `kubectl get sc` | Métricas reales y StorageClass `gp3` |
| 7 | `fase4-ecr.png` | Fase 4 | `aws ecr describe-images ...` | Tags `v1.0.0`/`v1.1.0` y resultado de escaneo |
| ★ 8 | `fase5-pods.png` | Fase 5 | `kubectl -n andes-prod get all,hpa,pvc,ingress` | 2 API, 2 frontend, `postgres-0`, PVC `Bound` |
| 9 | `fase5-producto.png` | Fase 5 | Formulario del frontend o `POST /api/products` | Producto creado y visible tras refrescar |
| ★ 10 | `fase6-alb.png` | Fase 6 | Navegador en `http://<ALB>/` | Catálogo cargado y URL del ALB visible |
| 11 | `fase6-ingress.png` | Fase 6 | `kubectl describe ingress andes-market` | Hostname del ALB y rutas `/` y `/api` |
| ★ 12 | `fase7-hpa.png` | Fase 7 | `kubectl get hpa -w` | `TARGETS` sobre 60 % y réplicas subiendo de 2 |
| 13 | `fase7-k6.png` | Fase 7 | `k6 run load-test/products.js` | Resumen de 3 minutos, 30 VUs, `http_req_failed` bajo |
| 14 | `fase8-rollout.png` | Fase 8 | Bucle `rollout-loop.ps1` | Peticiones 200 durante el rollout, 0 errores |
| 15 | `fase8-error.png` | Fase 8 | `kubectl get pods`; `describe pod` | `ErrImagePull`/`ImagePullBackOff` con el evento de la imagen |
| ★ 16 | `fase8-history.png` | Fase 8 | `kubectl rollout history deployment/api` | Revisiones y `rollout undo` aplicado |
| 17 | `fase9-pipeline.png` | Fase 9 | GitHub Actions → workflow | Job en verde con build, push y rollout |
| ★ 18 | `fase9-cloudwatch.png` | Fase 9 | `aws logs tail ...` o consola | Logs JSON de la API con `method`, `path`, `status` |
| 19 | `fase9-destroy.png` | Fase 9 | `destroy-check.ps1` | Sin ALB, NAT ni EBS del proyecto |
| 20 | `q1-nat.png` | Pregunta 1 | `kubectl get nodes -o wide`; `aws ec2 describe-nat-gateways` | Nodos con IP privada y NAT `available` |
| 21 | `q2-hpa-sin-requests.png` | Pregunta 2 | Quitar `requests.cpu`; `kubectl get hpa` | `TARGETS <unknown>/60%` y evento `missing request for cpu` |
| 22 | `q3-pvc.png` | Pregunta 3 | Borrar `postgres-0`; `SELECT count(*)` | Pod recreado, PVC intacto y productos conservados |
| 23 | `q4-probes.png` | Pregunta 4 | `kubectl describe pod` | `Readiness probe failed` sin reinicio del contenedor |
| 24 | `q5-oidc.png` | Pregunta 5 | Consola IAM → Trust relationships | Condición `sub` del repo, sin llaves estáticas |
| 25 | `q6-costos.png` | Pregunta 6 | AWS Pricing Calculator / Billing | Supuestos y AWS Budget de 10 USD |

## Guion rápido de capturas

Ejecuta desde la raíz del repositorio, con `kubectl` ya configurado:

```powershell
# Fase 2
kubectl get nodes -o wide
aws eks describe-cluster --name andes-eks-lucia-sanchez --query "cluster.{version:version,status:status}"

# Fase 3
kubectl get pods -n kube-system
kubectl top nodes
kubectl get storageclass

# Fase 4
aws ecr describe-images --repository-name andes-market-api --query "imageDetails[].imageTags" --output table
aws ecr describe-images --repository-name andes-market-frontend --query "imageDetails[].imageTags" --output table

# Fase 5
kubectl -n andes-prod get all,hpa,pvc,ingress

# Fase 6
kubectl -n andes-prod describe ingress andes-market
kubectl -n andes-prod get ingress andes-market -o jsonpath="{.status.loadBalancer.ingress[0].hostname}"

# Fase 7
kubectl -n andes-prod get hpa api
kubectl -n andes-prod describe hpa api

# Fase 8
kubectl -n andes-prod rollout history deployment/api

# Fase 9
aws logs tail /aws/containerinsights/andes-eks-lucia-sanchez/application --since 30m
```

## Cómo insertar una captura en el informe

El generador incluye automáticamente hasta 8 imágenes de `docs/evidencias/`.
Si quieres insertar una captura dentro de una fase concreta, añade una línea
Markdown después del bloque de evidencia:

```markdown
![Rolling update sin errores](evidencias/fase8-rollout.png)
```

Y reduce el número de imágenes del anexo si el PDF supera 12 páginas:

```powershell
python docs\build-pdf.py --max-evidence 4
```

## Verificación final antes de entregar

- [ ] Las 25 evidencias existen en `docs/evidencias/` (o en `completas/`).
- [ ] Las 8 imágenes de la raíz son las marcadas con ★ o las más representativas.
- [ ] El PDF tiene **12 páginas o menos**.
- [ ] El código de estudiante y el enlace del video están en la portada.
- [ ] El README tiene el enlace del video.
- [ ] No hay secretos, llaves, `.tfstate` ni `terraform.tfvars` en Git.
- [ ] `terraform destroy` terminó y no quedan ALB, NAT ni EBS huérfanos.
- [ ] El AWS Budget de 10 USD está configurado con tu correo.
