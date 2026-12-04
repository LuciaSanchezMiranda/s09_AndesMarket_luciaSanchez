<div class="cover">
<p class="cover-eyebrow">Kubernetes y DevOps · S09 · AP7</p>
<h1>Despliegue de infraestructura Kubernetes en AWS</h1>
<p class="cover-sub">Andes Market · Amazon EKS · Terraform · GitHub Actions</p>
<hr>
<p><strong>Estudiante:</strong> Lucia Sanchez Miranda</p>
<p><strong>Código de estudiante:</strong> &lt;CÓDIGO&gt;</p>
<p><strong>Docente:</strong> &lt;DOCENTE&gt;</p>
<p><strong>Fecha:</strong> diciembre de 2026</p>
<p><strong>Repositorio:</strong> github.com/LuciaSanchezMiranda/s09_AndesMarket_luciaSanchez</p>
<p><strong>Video:</strong> &lt;ENLACE_AL_VIDEO&gt;</p>
</div>

## 1. Resumen ejecutivo

El presente trabajo implementa, con Infraestructura como Código, una plataforma para **Andes Market** sobre **Amazon EKS 1.37** en `us-east-1`. La solución crea una VPC `10.0.0.0/16` con dos zonas de disponibilidad, dos subredes públicas, dos privadas, un Internet Gateway y **un solo NAT Gateway** para controlar costos. El clúster se aprovisiona con Terraform y un *managed node group* de dos nodos `t3.small` en subredes privadas.

Sobre el clúster se despliega una aplicación de tres capas en el namespace `andes-prod`: **frontend** Nginx, **API** Node.js y **PostgreSQL** con StatefulSet y volumen EBS gp3 de 5 Gi. La exposición a Internet se realiza con un **Ingress ALB** que enruta `/` al frontend y `/api` a la API. El escalado se demuestra con un **HPA de 2 a 6 réplicas al 60 % de CPU** y una prueba de carga de tres minutos. La actualización sin cortes se valida con `maxUnavailable: 0`, `maxSurge: 1` y un bucle de peticiones; además se documenta un fallo intencional de imagen y su *rollback*. El pipeline de GitHub Actions usa **OIDC** para asumir un rol IAM, publica la imagen en ECR y actualiza el Deployment sin llaves estáticas. Los logs se envían a **CloudWatch** con Container Insights y los del plano de control de EKS.

El repositorio incluye scripts para recrear y destruir el ambiente, un overlay local para kind, pruebas de carga y este informe. El costo estimado con todo encendido 24/7 es de **US$ 160–170 mensuales**, coherente con los ~US$ 5 diarios indicados en la consigna; por ello el flujo de trabajo termina siempre con `terraform destroy` y una verificación de recursos huérfanos.

## 2. Arquitectura

![Diagrama de arquitectura de Andes Market en AWS](arquitectura.svg)

**Flujo de tráfico.** El usuario llega por HTTP al ALB, ubicado en las subredes públicas. El ALB tiene dos *target groups*: `/` envía al Service `frontend:8080` y `/api` al Service `api:3000`; ambos Services son `ClusterIP` y usan `target-type: ip`, por lo que el ALB entrega directamente a los pods. La API escribe y lee en PostgreSQL a través del Service headless `postgres:5432`. La base persiste en un PVC de 5 Gi respaldado por un volumen EBS gp3 gestionado por el driver EBS CSI.

**Salida a Internet.** Los nodos y pods viven en subredes privadas sin IP pública. Su tráfico saliente (descarga de imágenes desde ECR, APIs de AWS, CloudWatch, actualizaciones y NTP) sale por el NAT Gateway. Solo el ALB y el NAT Gateway están en subredes públicas.

**Entrega continua.** GitHub Actions se autentica con OIDC, asume un rol IAM limitado y publica imágenes en ECR. Luego usa `kubectl set image` y `kubectl rollout status` contra el clúster. El rol tiene una *access entry* de EKS con la política `AmazonEKSEditPolicy` restringida al namespace `andes-prod`; no puede administrar el clúster ni otros namespaces.

| Componente | Implementación | Archivo |
|---|---|---|
| Red | VPC 2 AZ, 2 subredes públicas, 2 privadas, IGW, 1 NAT, tags `kubernetes.io/role/*` | `infra/main.tf` |
| Clúster | EKS 1.37, OIDC, logs de plano de control, node group privado 1–3 nodos | `infra/main.tf` |
| Imágenes | 2 repositorios ECR con escaneo al subir y tags inmutables | `infra/main.tf` |
| IRSA | Roles para EBS CSI, ALB Controller y CloudWatch agent | `infra/iam-*.tf`, `infra/observability.tf` |
| CI/CD | Rol OIDC de GitHub + access entry namespace-scoped | `infra/iam-github-actions.tf` |
| Aplicación | Namespace, ConfigMap, Secret externo, StatefulSet, Deployments, Services | `k8s/base/` |
| Exposición | Ingress `alb`, internet-facing, rutas `/` y `/api` | `k8s/base/50-ingress.yaml` |
| Escalado | HPA CPU 60 %, 2–6 réplicas, behavior de subida/bajada | `k8s/base/40-hpa.yaml` |
| Observabilidad | Container Insights + logs de EKS en CloudWatch | `infra/observability.tf` |

**Decisiones de seguridad.** Los nodos están en subredes privadas; las imágenes se ejecutan como usuario no root (`node`, `nginx`, `postgres`); los pods usan `runAsNonRoot`, `allowPrivilegeEscalation: false`, `capabilities.drop: ALL`, `seccompProfile: RuntimeDefault` y, salvo PostgreSQL, `readOnlyRootFilesystem: true`. El namespace aplica el estándar **Pod Security Standards restricted**. Las credenciales de la base se crean fuera de Git con `scripts/create-secret.ps1`; no hay Secrets en texto plano ni `.tfstate` versionado. La cuenta de servicio de la aplicación no monta el token de Kubernetes (`automountServiceAccountToken: false`).

## 3. Evidencias por fase

> **Cómo usar esta sección.** Las capturas deben ser propias y tomadas durante la ejecución real en AWS. En cada fase se indica el comando y el nombre de archivo sugerido en `docs/evidencias/`. El generador incluye automáticamente hasta ocho imágenes de esa carpeta en un anexo compacto; el resto se conserva en `docs/evidencias/completas/` para no superar las 12 páginas. La lista completa está en `docs/checklist-evidencias.md`. Después de guardar las capturas, ejecuta `.\docs\build-pdf.ps1`.

### Fase 1 · Red base con IaC

**Implementación.** `infra/main.tf` crea la VPC, las cuatro subredes, el Internet Gateway, un NAT Gateway único, las rutas y las etiquetas de descubrimiento del ALB. Las subredes públicas llevan `kubernetes.io/role/elb=1`; las privadas, `kubernetes.io/role/internal-elb=1`. Todos los recursos llevan `Proyecto=AP7`, `Alumno=Lucia Sanchez Miranda` y `ManagedBy=Terraform`.

```powershell
cd infra
terraform init
terraform plan -out=tfplan
terraform apply tfplan
terraform output vpc_id
```

> **Evidencia 1.1:** salida de `terraform plan` (resumen de recursos) y captura de la VPC en la consola con las 4 subredes y sus tags. Guardar como `docs/evidencias/fase1-plan.png` y `fase1-vpc.png`.

**Resultado esperado.** El plan muestra 4 subredes, 1 NAT Gateway, 1 Internet Gateway y los recursos de EKS/ECR. En la consola, la VPC tiene dos subredes públicas (`10.0.101.0/24`, `10.0.102.0/24`) y dos privadas (`10.0.1.0/24`, `10.0.2.0/24`).

### Fase 2 · Clúster EKS

**Implementación.** El clúster se llama `andes-eks-lucia-sanchez`, usa Kubernetes **1.37** (soporte estándar hasta diciembre de 2027) y un *managed node group* con dos nodos `t3.small` en subredes privadas, mínimo 1 y máximo 3. Se habilita OIDC (`enable_irsa = true`) y el creador del clúster queda como administrador mediante *access entry*.

```powershell
aws eks update-kubeconfig --region us-east-1 --name andes-eks-lucia-sanchez
kubectl get nodes -o wide
aws eks describe-cluster --name andes-eks-lucia-sanchez --query "cluster.{version:version,status:status,endpoint:endpoint}"
```

> **Evidencia 2.1:** `kubectl get nodes -o wide` con los dos nodos en `Ready` y sus IP privadas; captura del clúster en la consola. Guardar como `docs/evidencias/fase2-nodes.png` y `fase2-cluster.png`.

**Resultado esperado.** Dos nodos `Ready`, con IPs `10.0.1.x`/`10.0.2.x`, sin IP pública. La versión del clúster es 1.37.

### Fase 3 · Complementos del clúster

**Implementación.** Terraform instala el addon **EBS CSI** con su rol IRSA y crea la StorageClass `gp3`; además instala `amazon-cloudwatch-observability` con IRSA. `scripts/install-addons.ps1` instala **metrics-server 3.14.0** y **AWS Load Balancer Controller 3.7.1** con Helm, usando el rol IRSA `aws_load_balancer_controller_role_arn` y la anotación `eks.amazonaws.com/role-arn` en la ServiceAccount.

```powershell
.\scripts\install-addons.ps1
kubectl get pods -n kube-system
kubectl top nodes
kubectl get storageclass
helm list -A
```

> **Evidencia 3.1:** pods de `kube-system` en `Running` (metrics-server, aws-load-balancer-controller, ebs-csi, cloudwatch), `kubectl top nodes` con CPU/memoria y `kubectl get sc` mostrando `gp3`. Guardar como `docs/evidencias/fase3-addons.png` y `fase3-top.png`.

**Resultado esperado.** metrics-server responde y `kubectl top nodes` muestra métricas; el ALB Controller tiene dos réplicas o una, con logs sin errores de permisos; la StorageClass `gp3` usa `ebs.csi.aws.com`.

### Fase 4 · Imágenes en ECR

**Implementación.** `apps/api/Dockerfile` y `apps/frontend/Dockerfile` son multi-stage y ejecutan como usuario no root (`node` y `nginx`). Terraform crea dos repositorios ECR con `scan_on_push = true` e inmutabilidad de tags. Las imágenes se publican con versión (`v1.0.0`, `v1.1.0`), no solo `latest`.

```powershell
.\scripts\build-push.ps1 -Tag v1.0.0
aws ecr describe-images --repository-name andes-market-api --query "imageDetails[].imageTags" --output table
aws ecr describe-images --repository-name andes-market-frontend --query "imageDetails[].imageTags" --output table
```

> **Evidencia 4.1:** consola de ECR con los dos repositorios, el resultado del escaneo y las etiquetas `v1.0.0`; salida de `aws ecr describe-images`. Guardar como `docs/evidencias/fase4-ecr.png`.

**Resultado esperado.** Dos repositorios (`andes-market-api`, `andes-market-frontend`), imágenes con tag de versión y estado de escaneo disponible.

### Fase 5 · Despliegue de la aplicación

**Implementación.** Todo vive en `andes-prod`. PostgreSQL es un StatefulSet de una réplica con PVC de 5 Gi, Service headless y credenciales en el Secret `db-credentials` (creado por script, fuera de Git). La API es un Deployment de dos réplicas con ConfigMap `api-config` y el Secret; el frontend es un Deployment de dos réplicas. Los tres contenedores declaran `requests`/`limits`, `readinessProbe`, `livenessProbe` y, en API/frontend, `startupProbe`.

```powershell
.\scripts\create-secret.ps1
.\scripts\deploy.ps1 -Tag v1.0.0
kubectl get all -n andes-prod
kubectl get pvc -n andes-prod
.\scripts\smoke-test.ps1 -BaseUrl http://<ALB>
```

> **Evidencia 5.1:** `kubectl get all -n andes-prod` con 2 pods de API, 2 de frontend y `postgres-0`; `kubectl get pvc` con `data-postgres-0` en `Bound`; y la operación POST/GET de un producto. Guardar como `docs/evidencias/fase5-pods.png` y `fase5-producto.png`.

**Resultado esperado.** Los pods están `Running` y `Ready`. El POST devuelve `201` con `id`; el GET posterior incluye el producto, lo que demuestra que la API llegó a PostgreSQL.

### Fase 6 · Exposición con Ingress (ALB)

**Implementación.** El Ingress `andes-market` usa `ingressClassName: alb`, `scheme: internet-facing`, `target-type: ip` y rutas `/api` → `api:3000`, `/` → `frontend:8080`. El AWS Load Balancer Controller crea el ALB, los *target groups*, las reglas y los *security groups* necesarios.

```powershell
kubectl -n andes-prod describe ingress andes-market
kubectl -n andes-prod get ingress andes-market -o jsonpath="{.status.loadBalancer.ingress[0].hostname}"
```

> **Evidencia 6.1:** URL pública del ALB abierta en el navegador mostrando el catálogo y un producto; `kubectl describe ingress` con el hostname del ALB y las dos rutas. Guardar como `docs/evidencias/fase6-alb.png` y `fase6-ingress.png`.

**Resultado esperado.** `http://<alb-dns>/` muestra el frontend y `http://<alb-dns>/api/products` devuelve JSON. El ALB tarda 2–4 minutos en quedar `Active`.

### Fase 7 · Escalado automático

**Implementación.** El HPA `api` escala de 2 a 6 réplicas al 60 % de CPU, con `scaleUp` agresivo y `scaleDown` con ventana de estabilización de 120 s. La prueba de carga usa k6 con 30 usuarios virtuales durante 3 minutos contra `GET /api/products`.

```powershell
kubectl -n andes-prod get hpa api -w
# En otra terminal:
$env:BASE_URL="http://<ALB>"
k6 run load-test/products.js
```

> **Evidencia 7.1:** salida de `kubectl get hpa -w` donde se vea `TARGETS` subir por encima de 60 %, `REPLICAS` aumentar y luego volver a 2; resumen de k6 con `http_req_failed` bajo y latencias. Guardar como `docs/evidencias/fase7-hpa.png` y `fase7-k6.png`.

**Resultado esperado.** El HPA pasa de 2 a 3–6 réplicas durante la carga y, tras la ventana de estabilización, desciende de nuevo a 2. `kubectl describe hpa api` muestra los eventos `SuccessfulRescale`.

### Fase 8 · Actualización sin cortes y rollback

**Implementación.** La API expone `GET /api/version`, que devuelve `APP_VERSION`. Se publica `v1.1.0` con un cambio visible y se actualiza con `kubectl set image` + `kubectl set env`; la estrategia es `maxUnavailable: 0`, `maxSurge: 1`. Mientras se actualiza, un bucle de `curl` verifica que no haya errores. Luego se despliega a propósito `v1.2.0` con una etiqueta inexistente para provocar `ErrImagePull`, se diagnostica y se revierte.

```powershell
# Terminal 1: bucle de disponibilidad
.\load-test\rollout-loop.ps1 -BaseUrl http://<ALB> -DurationSeconds 300

# Terminal 2: actualización buena
.\scripts\build-push.ps1 -Tag v1.1.0 -ApiTag v1.1.0
kubectl -n andes-prod set image deployment/api api=<ECR>/andes-market-api:v1.1.0
kubectl -n andes-prod set env deployment/api APP_VERSION=v1.1.0
kubectl -n andes-prod rollout status deployment/api

# Falla intencional
kubectl -n andes-prod set image deployment/api api=<ECR>/andes-market-api:v1.2.0
kubectl -n andes-prod rollout status deployment/api --timeout=60s
kubectl -n andes-prod get pods
kubectl -n andes-prod describe pod <pod-con-error>
kubectl -n andes-prod logs deployment/api --tail=50

# Rollback
kubectl -n andes-prod rollout undo deployment/api
kubectl -n andes-prod rollout history deployment/api
```

> **Evidencia 8.1:** salida del bucle sin errores (todas las peticiones 200); `kubectl get pods` con `ErrImagePull`/`ImagePullBackOff`; `kubectl describe pod` con el evento de imagen inexistente; `kubectl rollout history` con las revisiones y el `undo`. Guardar como `docs/evidencias/fase8-rollout.png`, `fase8-error.png` y `fase8-history.png`.

**Resultado esperado.** El bucle termina con 0 errores. La versión mala queda en `ErrImagePull` sin afectar a los pods sanos (por `maxUnavailable: 0`). `rollout undo` devuelve la revisión anterior y los pods vuelven a `Running`.

### Fase 9 · CI/CD, observabilidad y limpieza

**Implementación.** `.github/workflows/api-deploy.yml` se ejecuta en cada push a `main` que toque `apps/api/**`. Usa `permissions: id-token: write`, asume `secrets.AWS_ROLE_ARN` con OIDC, publica la imagen en ECR con tag único (`sha-run_attempt`) y actualiza el Deployment con `kubectl set image` y `rollout status`. El rol se crea en Terraform y tiene una *access entry* limitada a `andes-prod`. Container Insights envía los logs de los contenedores a CloudWatch; el plano de control de EKS también tiene logs habilitados.

```powershell
# Configuración única del repositorio
terraform -chdir=infra output -raw github_actions_role_arn
# Guardar ese valor como secreto AWS_ROLE_ARN en GitHub

# Logs de la aplicación
aws logs tail /aws/containerinsights/andes-eks-lucia-sanchez/application --follow
aws logs tail /aws/eks/andes-eks-lucia-sanchez/cluster --follow

# Destrucción y verificación
.\scripts\destroy-check.ps1
```

> **Evidencia 9.1:** ejecución exitosa del workflow en GitHub Actions; captura de CloudWatch con logs JSON de la API; salida de `terraform destroy` y de `destroy-check.ps1` mostrando que no quedan ALB, NAT Gateway ni volúmenes EBS. Guardar como `docs/evidencias/fase9-pipeline.png`, `fase9-cloudwatch.png` y `fase9-destroy.png`.

**Resultado esperado.** El workflow termina en verde y el rollout se completa. CloudWatch muestra los logs de la API con `method`, `path`, `status` y `durationMs`. La verificación final no lista ALB, NAT Gateway ni volúmenes EBS del proyecto.

## 4. Preguntas de comprensión

### 4.1 ¿Por qué los nodos están en subredes privadas y qué función cumple el NAT Gateway? ¿Qué dejaría de funcionar si lo eliminas con el clúster activo?

Los nodos están en subredes privadas para que no tengan IP pública ni ruta directa desde Internet. Así, un atacante no puede alcanzar la instancia del nodo, sus puertos de kubelet ni los pods; solo el ALB, ubicado en subredes públicas, recibe tráfico. El clúster mantiene su endpoint público para que el estudiante ejecute `kubectl`, pero los nodos se comunican con el plano de control por el endpoint privado.

El NAT Gateway hace SNAT: permite que los nodos y pods inicien conexiones salientes a Internet sin ser alcanzables desde fuera. Se usa para descargar imágenes desde ECR (si no hay VPC endpoints), llamar a APIs de AWS, enviar logs a CloudWatch, obtener actualizaciones y sincronizar la hora. Si se elimina con el clúster activo, los pods que ya están corriendo y servidos por el ALB pueden seguir respondiendo, pero los nuevos pods o reinicios fallarán al descargar la imagen; también fallarán CloudWatch, la rotación de credenciales y cualquier dependencia externa. La solución correcta no es abrir los nodos, sino restaurar el NAT o crear VPC endpoints para ECR, S3, CloudWatch Logs y STS.

> **Evidencia Q1:** `kubectl get nodes -o wide` mostrando IPs privadas y `aws ec2 describe-nat-gateways` con el NAT en `available`. Guardar como `docs/evidencias/q1-nat.png`.

### 4.2 Quita los requests de CPU del Deployment de api. ¿El HPA sigue escalando? Explica por qué y demuéstralo.

No, con un objetivo de tipo `Utilization` el HPA deja de escalar. El cálculo es `uso_actual / request_de_cpu * 100`; si el contenedor no declara `requests.cpu`, el denominador no existe y el HPA no puede calcular el porcentaje. `kubectl get hpa` muestra `TARGETS <unknown>/60%` y los eventos indican `failed to get cpu utilization: missing request for cpu`. metrics-server sí reporta el uso, pero el HPA necesita el request para convertirlo en porcentaje.

La demostración es:

```powershell
# 1. Ver el HPA funcionando
kubectl -n andes-prod get hpa api

# 2. Quitar el request de CPU (los límites se conservan)
kubectl -n andes-prod patch deployment api --type=json `
  -p='[{"op":"remove","path":"/spec/template/spec/containers/0/resources/requests/cpu"}]'

# 3. Esperar y observar
kubectl -n andes-prod get hpa api
kubectl -n andes-prod describe hpa api

# 4. Restaurar
kubectl -n andes-prod set resources deployment/api --requests=cpu=100m --limits=cpu=500m
```

Si en lugar de `averageUtilization` se usara `averageValue` (por ejemplo, 200 m de CPU por pod), el HPA podría escalar sin requests porque compara valores absolutos. En este proyecto se usa `Utilization` a propósito y se declaran requests en API, frontend y PostgreSQL, que es la buena práctica.

> **Evidencia Q2:** captura de `kubectl get hpa` con `<unknown>/60%` y del evento `missing request for cpu`, y luego la restauración con requests. Guardar como `docs/evidencias/q2-hpa-sin-requests.png`.

### 4.3 Borra el pod de la base de datos. ¿Se pierden los productos? ¿Qué objetos de Kubernetes lo evitan y cómo?

No se pierden. El pod de PostgreSQL es `postgres-0`, creado por un **StatefulSet** de una réplica. Al borrar el pod, el controlador del StatefulSet crea uno nuevo con el mismo nombre y lo vuelve a montar sobre el mismo **PersistentVolumeClaim** (`data-postgres-0`). El PVC solicita 5 Gi a la StorageClass `gp3`, que el driver EBS CSI traduce a un volumen EBS; el PV y el volumen contienen los datos. El Service headless `postgres` da un nombre DNS estable y el Secret conserva la contraseña, así que la API se reconecta sin cambios.

Los objetos que lo evitan son: **StatefulSet** (identidad estable y recreación), **PVC/PV** (persistencia), **StorageClass/EBS CSI** (aprovisionamiento del volumen) y **Service headless** (descubrimiento). Si se borrara el PVC o se cambiara la `reclaimPolicy` a `Delete`, el PV y el volumen EBS se eliminarían y los datos se perderían. También se perderían si se borrara el namespace completo.

```powershell
kubectl -n andes-prod get pvc
kubectl -n andes-prod delete pod postgres-0
kubectl -n andes-prod get pods -w
kubectl -n andes-prod get pvc
kubectl -n andes-prod exec postgres-0 -- psql -U andesapp -d andesmarket -c "SELECT count(*) FROM products;"
```

> **Evidencia Q3:** `kubectl get pvc` antes y después, el nuevo `postgres-0` en `Running` y el `SELECT count(*)` con los productos intactos. Guardar como `docs/evidencias/q3-pvc.png`.

### 4.4 ¿Qué diferencia hay entre readinessProbe y livenessProbe? ¿Qué pasaría en tu aplicación si configuras mal cada una?

La **readinessProbe** decide si un pod recibe tráfico: si falla, Kubernetes lo quita de los *endpoints* del Service, pero **no lo reinicia**. La **livenessProbe** decide si el contenedor sigue vivo: si falla, kubelet lo **reinicia**. La primera protege la disponibilidad; la segunda recupera procesos colgados.

Si la readiness está mal configurada (demasiado estricta, con una dependencia lenta o un path incorrecto), los pods nunca pasan a `Ready`, el Deployment se queda sin endpoints, el ALB marca los targets como unhealthy y los usuarios reciben 503; además, un rollout puede quedar bloqueado. Si es demasiado laxa, se envía tráfico a pods que aún no están listos. Si la liveness está mal configurada (por ejemplo, apuntando a la base de datos o con un timeout muy bajo), una caída temporal de PostgreSQL provoca que **todos** los pods de la API se reinicien en cascada, empeorando la caída y produciendo `CrashLoopBackOff`.

En este proyecto la API usa `/health` para liveness (solo confirma que el proceso responde) y `/ready` para readiness (ejecuta `SELECT 1` contra PostgreSQL). Así, si la base falla, los pods se marcan como no listos pero no se reinician; cuando la base vuelve, vuelven a recibir tráfico. El frontend usa `/health` para ambas porque es un servidor estático sin dependencias críticas.

> **Evidencia Q4:** `kubectl describe pod` de un pod de API mostrando `Readiness probe failed` sin reinicios, y el `livenessProbe` configurado contra `/health`. Guardar como `docs/evidencias/q4-probes.png`.

### 4.5 ¿Por qué usar IRSA (o Pod Identity) y OIDC en lugar de llaves de acceso de AWS, tanto en el clúster como en el pipeline?

Porque las llaves estáticas son un secreto de larga duración que hay que copiar, rotar y proteger; si se filtran, cualquiera las usa hasta que se revoquen. IRSA y EKS Pod Identity permiten que una **ServiceAccount** de Kubernetes asuma un rol IAM mediante un token OIDC de corta duración. El pod no recibe `AWS_ACCESS_KEY_ID` ni `AWS_SECRET_ACCESS_KEY`: recibe credenciales temporales, renovadas automáticamente, y el rol solo tiene los permisos que necesita. Además, cada rol se asocia a una ServiceAccount concreta y las llamadas quedan auditadas en CloudTrail.

En este proyecto hay tres roles IRSA: el **EBS CSI driver** (crear/gestionar volúmenes), el **AWS Load Balancer Controller** (crear ALB, target groups y security groups) y el **CloudWatch agent** (enviar logs y métricas). El pipeline usa el mismo principio con el proveedor OIDC de GitHub: el workflow pide un token, asume `AWS_ROLE_ARN` y recibe credenciales temporales; la confianza está limitada a `repo:LuciaSanchezMiranda/s09_AndesMarket_luciaSanchez:ref:refs/heads/main`. No hay llaves en GitHub Secrets, ni en el repositorio, ni en los pods. El rol del pipeline, además, solo tiene `AmazonEKSEditPolicy` sobre `andes-prod`, no administración total del clúster.

> **Evidencia Q5:** captura del rol con la relación de confianza OIDC (condición `sub`) y del workflow con `permissions: id-token: write`, sin secretos de tipo `AWS_ACCESS_KEY_ID`. Guardar como `docs/evidencias/q5-oidc.png`.

### 4.6 ¿Cuánto costaría tu ambiente encendido 24/7 durante un mes y qué dos cambios harías para reducir ese costo?

Con precios de referencia de `us-east-1` y 730 horas al mes, el costo aproximado es:

| Concepto | Cálculo | USD/mes |
|---|---:|---:|
| Plano de control EKS | 0,10 USD/h × 730 | 73,00 |
| 2 nodos t3.small | 0,0208 USD/h × 2 × 730 | 30,37 |
| NAT Gateway | 0,045 USD/h × 730 | 32,85 |
| Datos procesados por NAT (20 GB) | 0,045 USD/GB × 20 | 0,90 |
| ALB | 0,0225 USD/h × 730 | 16,43 |
| LCU del ALB (estimado) | uso moderado | 5,00 |
| IP pública del NAT | 0,005 USD/h × 730 | 3,65 |
| EBS gp3 5 Gi | 0,08 USD/GB-mes × 5 | 0,40 |
| ECR (2 GB) | 0,10 USD/GB-mes × 2 | 0,20 |
| CloudWatch (logs/métricas) | estimado | 5,00 |
| **Total aproximado** | | **~167,80** |

El total ronda **US$ 160–170 al mes**, consistente con los ~US$ 5 diarios de la consigna. Dos cambios concretos para reducirlo: **(1)** destruir el ambiente fuera del horario de trabajo (`terraform destroy` al terminar cada jornada); si se usa 4 horas al día durante 20 días, el costo baja a ~US$ 20–25 al mes, porque EKS, NAT y ALB se facturan por hora. **(2)** cambiar el node group a **capacidad Spot** y reducir a un nodo cuando no haya carga; un `t3.small` Spot cuesta una fracción del bajo demanda y el HPA sigue funcionando. Otras mejoras posibles son usar Savings Plans para EC2 y revisar la retención de logs; el plano de control de EKS (US$ 73/mes) solo se evita destruyendo el clúster.

> **Evidencia Q6:** captura de AWS Pricing Calculator con los supuestos y del AWS Budget de 10 USD configurado. Guardar como `docs/evidencias/q6-costos.png`.

## 5. Problemas encontrados y soluciones

| Problema | Diagnóstico | Solución aplicada |
|---|---|---|
| `terraform.tfvars.example` declaraba `cluster_name` sin variable | `terraform plan` fallaba por variable no declarada | Se agregó la variable `cluster_name` con `coalesce` y validación |
| Nginx usaba `resolver 127.0.0.11` (DNS de Docker) | En Kubernetes ese resolver no existe y `/api` fallaba desde el frontend | Se reemplazó por `proxy_pass http://api:3000` y el ALB enruta `/api` directamente a la API |
| PostgreSQL no inicializaba en el volumen EBS | El volumen podía contener `lost+found` y `initdb` exige un directorio vacío | Se configuró `PGDATA=/var/lib/postgresql/data/pgdata` |
| El HPA mostraba `<unknown>/60%` | Faltaban `requests.cpu` en el Deployment | Se declararon requests en API, frontend y PostgreSQL; se documentó la prueba en Q2 |
| El ALB no se creaba | Faltaba el rol IRSA del AWS Load Balancer Controller | Se creó el rol con la política oficial v3.7.1 y la anotación en la ServiceAccount |
| GitHub Actions no podía hacer `kubectl` | El rol OIDC no tenía acceso al clúster | Se agregó `aws_eks_access_entry` y `AmazonEKSEditPolicy` limitada a `andes-prod` |
| El rollout se quedó en `ErrImagePull` | La etiqueta `v1.2.0` no existía en ECR | Se diagnosticó con `describe pod` y `logs`, y se revirtió con `rollout undo` |

## 6. Conclusiones

- La infraestructura completa se recrea desde cero con Terraform y scripts; no depende de pasos manuales en la consola.
- Los nodos en subredes privadas, el único NAT Gateway, IRSA y el pipeline con OIDC reducen la superficie de ataque y evitan secretos de larga duración.
- La aplicación de tres capas funciona con ConfigMap, Secret externo, PVC, probes, límites y PDB; el ALB enruta `/` y `/api` correctamente.
- El HPA y la prueba de carga demuestran escalado y desescalado; el rolling update con `maxUnavailable: 0` y el bucle de `curl` demuestran actualizaciones sin cortes.
- El fallo intencional de imagen y el `rollback` quedan documentados con diagnóstico, no solo con el síntoma.
- El costo es el principal riesgo del ejercicio: el flujo termina con `terraform destroy` y verificación de ALB, NAT y EBS huérfanos.

## 7. Anexo · Recrear y destruir

```powershell
# 1. Prerrequisitos y configuración
Copy-Item infra\terraform.tfvars.example infra\terraform.tfvars
# Edita budget_email y, si aplica, tu IP en cluster_endpoint_public_access_cidrs
cd infra
terraform init
terraform apply

# 2. Addons y aplicación
cd ..
.\scripts\install-addons.ps1
.\scripts\create-secret.ps1
.\scripts\build-push.ps1 -Tag v1.0.0
.\scripts\deploy.ps1 -Tag v1.0.0

# 3. Verificación
kubectl get nodes -o wide
kubectl -n andes-prod get all,hpa,pvc,ingress
.\scripts\smoke-test.ps1

# 4. Destrucción y verificación de huérfanos
.\scripts\destroy-check.ps1
```

**Checklist de limpieza:** eliminar el Ingress para que el ALB se borre, esperar 5 minutos si Terraform falla por el ALB, ejecutar `terraform destroy`, confirmar que no quedan ALB, NAT Gateway, volúmenes EBS ni repositorios ECR, y revisar el AWS Budget y Billing.
