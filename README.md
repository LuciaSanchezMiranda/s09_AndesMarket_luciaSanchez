# Andes Market · S09 AP7

Práctica individual de **Kubernetes y DevOps**: infraestructura como código en AWS, aplicación de tres capas en Amazon EKS, exposición con ALB, escalado automático, despliegue sin cortes con rollback, pipeline con OIDC y observabilidad en CloudWatch.

**Estudiante:** Lucia Sanchez Miranda
**Repositorio:** [github.com/LuciaSanchezMiranda/s09_AndesMarket_luciaSanchez](https://github.com/LuciaSanchezMiranda/s09_AndesMarket_luciaSanchez)
**Región:** `us-east-1` · **Kubernetes:** 1.37 · **Namespace:** `andes-prod`

| Entregable | Enlace |
|---|---|
| Informe PDF (máx. 12 páginas) | [`docs/informe.pdf`](docs/informe.pdf) |
| Informe editable | [`docs/informe.md`](docs/informe.md) |
| Guion del video | [`docs/guion-video.md`](docs/guion-video.md) |
| Checklist de evidencias | [`docs/checklist-evidencias.md`](docs/checklist-evidencias.md) |
| Video (5–8 min) | **Pendiente de grabar: reemplazar este texto por el enlace** |

![Arquitectura de Andes Market en AWS](docs/arquitectura.svg)

---

## 1. Qué incluye

- **VPC** `10.0.0.0/16` en dos zonas de disponibilidad, dos subredes públicas, dos privadas, Internet Gateway y **un solo NAT Gateway**.
- **Amazon EKS 1.37** con OIDC/IRSA y un *managed node group* de 2 nodos `t3.small` (mínimo 1, máximo 3) en subredes privadas.
- **Aplicación de tres capas** en `andes-prod`:
  - `frontend`: Nginx sin privilegios, 2 réplicas.
  - `api`: Node.js + Express, 2 réplicas, `GET/POST /api/products`.
  - `postgres`: StatefulSet de 1 réplica con PVC EBS gp3 de 5 GiB y Service headless.
- **Ingress ALB** internet-facing: `/` → frontend, `/api` → API, con `target-type: ip`.
- **HPA** de 2 a 6 réplicas al 60 % de CPU y prueba de carga k6 de 3 minutos.
- **RollingUpdate** `maxUnavailable: 0`, `maxSurge: 1`, demostración `v1.1.0`, fallo intencional `v1.2.0` y `kubectl rollout undo`.
- **CI/CD con GitHub Actions y OIDC**: sin llaves estáticas, imágenes en ECR y `kubectl` limitado al namespace `andes-prod`.
- **CloudWatch**: logs del plano de control de EKS y de la aplicación con Container Insights.
- **Terraform** para VPC, EKS, ECR, roles IRSA, rol OIDC de GitHub, addon de observabilidad y AWS Budget.
- **Práctica local gratis** con Docker Compose y con kind + Kustomize.

## 2. Estructura del repositorio

```text
.
├── apps/
│   ├── api/                 API Node.js, Dockerfile y SQL de inicialización
│   └── frontend/            Nginx sin privilegios + catálogo web
├── infra/                   Terraform: VPC, EKS, ECR, IRSA, OIDC y Budget
├── k8s/
│   ├── base/                Manifiestos de producción (Kustomize base)
│   └── overlays/local/      Overlay para kind (StorageClass standard, Ingress nginx)
├── local/kind/              Scripts para crear el clúster local gratis
├── scripts/                 Secret, addons, build/push, deploy y destroy-check
├── load-test/               k6 y bucle de peticiones durante el rollout
├── docs/                    Informe, diagrama, guion, checklist y PDF
└── .github/workflows/       CI/CD de API y frontend + validaciones
```

## 3. Requisitos

| Herramienta | Versión mínima | Verificar |
|---|---|---|
| AWS CLI v2 | 2.x | `aws --version` |
| Terraform | 1.6+ (probado con 1.17.3) | `terraform version` |
| kubectl | **1.37** (el clúster no acepta clientes muy antiguos) | `kubectl version --client` |
| Helm | 3.x | `helm version` |
| Docker Desktop | 24+ | `docker version` |
| k6 (solo pruebas de carga) | 0.49+ | `k6 version` |
| Python (solo PDF) | 3.9+ | `python --version` |

Instalación rápida en Windows:

```powershell
winget install -e --id Amazon.AWSCLI
winget install -e --id Hashicorp.Terraform
winget install -e --id Kubernetes.kubectl
winget install -e --id Helm.Helm
winget install -e --id Grafana.k6
winget install -e --id Python.Python.3.13
```

> **Costo:** EKS, NAT Gateway, ALB y los nodos se cobran por hora. No ejecutes `terraform apply` sin autorización, sin presupuesto configurado y sin intención de destruir al terminar. La estimación completa está en el informe.

## 4. Prueba local con Docker Compose (sin AWS)

```powershell
Copy-Item .env.example .env
# Edita .env y cambia POSTGRES_PASSWORD
docker compose up --build
```

Abre **http://localhost:8081**. Para detener y borrar la base local:

```powershell
docker compose down -v
```

El archivo `.env` está ignorado por Git.

## 5. Práctica local con kind (sin AWS, con Kubernetes real)

Requiere Docker, `kind`, `kubectl` y `helm`.

```powershell
.\local\kind\up.ps1
```

El script crea un clúster de 3 nodos, instala ingress-nginx y metrics-server, construye las imágenes, crea el Secret y aplica `k8s/overlays/local`. Abre **http://localhost:18080** (el script elige otro puerto si está ocupado). Detalle en [`local/kind/README.md`](local/kind/README.md).

```powershell
.\local\kind\down.ps1
```

## 6. Despliegue en AWS paso a paso

### 6.1 Configurar credenciales y presupuesto

```powershell
aws configure
aws sts get-caller-identity
aws configure get region
```

Confirma que la cuenta es la correcta, que tienes cuota para 2 instancias `t3.small` y que no hay un clúster EKS previo con el mismo nombre. El presupuesto se crea con Terraform si defines `budget_email`.

### 6.2 Configurar Terraform

```powershell
Copy-Item infra\terraform.tfvars.example infra\terraform.tfvars
```

Edita `infra/terraform.tfvars`:

- `budget_email`: tu correo real para las alertas de 10 USD.
- `cluster_endpoint_public_access_cidrs`: idealmente `["TU_IP/32"]` en lugar de `0.0.0.0/0`.
- `github_repository`: debe coincidir con `owner/repo`.
- `create_github_oidc_provider`: déjalo en `true` salvo que la cuenta ya tenga el proveedor OIDC de GitHub; en ese caso usa `false`.
- `node_instance_type`: `t3.small` (económico) o `c7i-flex.large`.

`terraform.tfvars` **no se versiona**.

### 6.3 Crear la infraestructura

```powershell
cd infra
terraform init
terraform plan -out=tfplan
terraform apply tfplan
cd ..
```

Guarda la salida de `terraform output`, especialmente `github_actions_role_arn`, que se usará en GitHub.

### 6.4 Configurar kubectl y verificar nodos

```powershell
aws eks update-kubeconfig --region us-east-1 --name andes-eks-lucia-sanchez
kubectl get nodes -o wide
kubectl get pods -n kube-system
```

Los nodos deben estar `Ready`, con IPs `10.0.1.x`/`10.0.2.x` y sin IP pública.

### 6.5 Instalar metrics-server y AWS Load Balancer Controller

```powershell
.\scripts\install-addons.ps1
kubectl top nodes
kubectl get storageclass
```

El script obtiene el ARN del rol IRSA desde Terraform y lo anota en la ServiceAccount del controlador. En Linux/macOS: `./scripts/install-addons.sh`.

### 6.6 Crear el Secret de la base de datos

```powershell
.\scripts\create-secret.ps1
```

Genera una contraseña aleatoria y crea `db-credentials` en `andes-prod`. No se imprime ni se guarda en Git. Si PostgreSQL ya inicializó su volumen, cambiar el Secret no cambia la clave existente.

### 6.7 Construir y publicar las imágenes

```powershell
.\scripts\build-push.ps1 -Tag v1.0.0
```

Publica `andes-market-api:v1.0.0` y `andes-market-frontend:v1.0.0` en ECR. En Linux/macOS: `./scripts/build-push.sh v1.0.0`.

### 6.8 Desplegar la aplicación

```powershell
.\scripts\deploy.ps1 -Tag v1.0.0
kubectl -n andes-prod get all,hpa,pvc,ingress
```

El script renderiza `k8s/base`, reemplaza las imágenes, crea el Secret si falta y espera los rollouts. El ALB tarda 2–4 minutos en quedar `Active`.

```powershell
kubectl -n andes-prod get ingress andes-market -w
```

Cuando aparezca el hostname:

```powershell
.\scripts\smoke-test.ps1
```

El smoke test hace `GET /health`, `GET /api/version`, `GET /api/products`, un `POST /api/products` y confirma que el producto aparezca en la lista.

### 6.9 Prueba de carga y HPA

```powershell
# Terminal 1
kubectl -n andes-prod get hpa api -w

# Terminal 2
$env:BASE_URL = "http://<ALB>"
k6 run load-test/products.js
```

El HPA debe superar el 60 % de CPU, crear réplicas y volver a 2 tras la ventana de estabilización. Si no escala, revisa `kubectl top pods`, `kubectl describe hpa api` y que existan `requests.cpu`.

## 7. Actualización sin cortes, fallo y rollback

```powershell
# Terminal 1: disponibilidad continua durante 5 minutos
.\load-test\rollout-loop.ps1 -BaseUrl http://<ALB> -DurationSeconds 300

# Terminal 2: versión buena
.\scripts\build-push.ps1 -Tag v1.1.0
kubectl -n andes-prod set image deployment/api api=<ECR>/andes-market-api:v1.1.0
kubectl -n andes-prod set env deployment/api APP_VERSION=v1.1.0
kubectl -n andes-prod annotate deployment/api kubernetes.io/change-cause="Demo v1.1.0" --overwrite
kubectl -n andes-prod rollout status deployment/api
```

El bucle no debe registrar errores. Luego provoca el fallo y revierte:

```powershell
kubectl -n andes-prod set image deployment/api api=<ECR>/andes-market-api:v1.2.0
kubectl -n andes-prod rollout status deployment/api --timeout=60s
kubectl -n andes-prod get pods
kubectl -n andes-prod describe pod <pod-con-error>

kubectl -n andes-prod rollout undo deployment/api
kubectl -n andes-prod rollout history deployment/api
```

Con `maxUnavailable: 0`, el pod sano sigue atendiendo mientras el nuevo falla en `ErrImagePull`; el rollback devuelve la revisión anterior.

## 8. CI/CD con GitHub Actions y OIDC

El pipeline **no usa `AWS_ACCESS_KEY_ID` ni `AWS_SECRET_ACCESS_KEY`**. GitHub emite un token OIDC de corta duración y el workflow asume un rol IAM.

1. Obtén el ARN del rol:

   ```powershell
   terraform -chdir=infra output -raw github_actions_role_arn
   ```

2. En GitHub: **Settings → Secrets and variables → Actions → New repository secret**.
   Nombre: `AWS_ROLE_ARN`. Valor: el ARN anterior.

3. El rol solo confía en `repo:LuciaSanchezMiranda/s09_AndesMarket_luciaSanchez:ref:refs/heads/main`
   y tiene `AmazonEKSEditPolicy` limitada al namespace `andes-prod`.

4. Haz push a `main` tocando `apps/api/**` o `apps/frontend/**`, o ejecuta el workflow manualmente desde **Actions**.

| Workflow | Disparador | Acción |
|---|---|---|
| `api-deploy.yml` | push a `main` en `apps/api/**` | build + push a ECR + rollout de la API |
| `frontend-deploy.yml` | push a `main` en `apps/frontend/**` | build + push a ECR + rollout del frontend |
| `terraform-ci.yml` | cambios en `infra/**` | `terraform fmt -check` + `validate` |
| `k8s-validate.yml` | cambios en `k8s/**` | `kubectl kustomize` + `kubeconform` |

## 9. Observabilidad

```powershell
# Logs de la aplicación (JSON: level, method, path, status, durationMs)
aws logs tail /aws/containerinsights/andes-eks-lucia-sanchez/application --follow

# Logs del plano de control de EKS
aws logs tail /aws/eks/andes-eks-lucia-sanchez/cluster --follow

# Estado de los addons
kubectl get pods -n kube-system
kubectl get pods -n amazon-cloudwatch
```

El agente de CloudWatch usa IRSA con el rol `${cluster}-cloudwatch-agent`. Container Insights y los logs del plano de control se crean desde Terraform; no hace falta instalar nada a mano.

## 10. Decisiones de seguridad

- Nodos y pods en subredes privadas; solo ALB y NAT en públicas.
- Imágenes multi-stage ejecutadas como usuario no root (`node`, `nginx`, `postgres`).
- Namespace con **Pod Security Standards `restricted`**; `runAsNonRoot`, `allowPrivilegeEscalation: false`, `capabilities.drop: ALL`, `seccompProfile: RuntimeDefault` y `readOnlyRootFilesystem` donde aplica.
- Sin `automountServiceAccountToken` en los pods de la aplicación.
- IRSA para EBS CSI, ALB Controller y CloudWatch; OIDC para GitHub Actions.
- Secret de base creado fuera de Git con un script.
- `.tfstate`, `.tfplan`, `.terraform/`, `.env` y `terraform.tfvars` ignorados.
- Endpoint público de EKS restringible por CIDR.
- ECR con tags inmutables y escaneo al subir.

## 11. Costos y limpieza

Con precios de referencia de `us-east-1` y 730 horas al mes, el ambiente encendido 24/7 cuesta aproximadamente **US$ 160–170**: EKS ~73, dos `t3.small` ~30, NAT ~33, ALB ~16 y el resto en EBS, ECR, logs y LCU. El detalle está en la sección 4.6 del informe.

**Destruye todo al terminar.** Orden recomendado:

```powershell
# 1. Elimina el Ingress para que el controlador borre el ALB
kubectl -n andes-prod delete ingress andes-market

# 2. Destruye la infraestructura y verifica huérfanos
.\scripts\destroy-check.ps1

# 3. Revisa AWS Billing y el AWS Budget
```

Si Terraform falla porque el ALB aún existe, espera 5 minutos y vuelve a ejecutar. Verifica que no queden ALB/NLB, NAT Gateways ni volúmenes EBS `available`. En Linux/macOS: `./scripts/destroy-check.sh`.

## 12. Solución de problemas

| Síntoma | Causa probable | Solución |
|---|---|---|
| `kubectl` devuelve error de versión | Cliente 1.32 contra clúster 1.37 | Actualiza kubectl a 1.37 |
| `terraform apply` falla por variable `cluster_name` | `terraform.tfvars` viejo | Usa el ejemplo actualizado; la variable ya existe |
| El HPA muestra `<unknown>/60%` | Falta `requests.cpu` | Restaura `set resources ... --requests=cpu=100m` |
| El ALB no se crea | Falta el ALB Controller o su IRSA | Ejecuta `install-addons.ps1` y revisa sus logs |
| PVC en `Pending` | Falta el driver EBS CSI o la StorageClass | Verifica el addon `aws-ebs-csi-driver` y `kubectl get sc gp3` |
| PostgreSQL no arranca | `PGDATA` mal configurado o volumen con datos | Usa `PGDATA=/var/lib/postgresql/data/pgdata` |
| API responde 503 | No conecta a PostgreSQL | Revisa Secret, Service `postgres` y logs de la API |
| Pod en `ErrImagePull` | Tag inexistente o ECR sin permisos | Corrige el tag; el pod sano sigue activo por `maxUnavailable: 0` |
| Workflow falla al asumir el rol | `AWS_ROLE_ARN` ausente o repo distinto | Revisa el secreto y la condición `sub` del rol |
| Queda un ALB tras `destroy` | El controlador lo borra de forma asíncrona | Espera 5 min y repite `terraform destroy` |

## 13. Entregables y evidencias

1. Repositorio con el código y este README.
2. Informe PDF de máximo 12 páginas en [`docs/informe.pdf`](docs/informe.pdf), con las 9 fases y las 6 respuestas.
3. Video de 5–8 minutos: enlace pendiente en la parte superior y en la portada del informe.
4. Capturas en `docs/evidencias/`, siguiendo [`docs/checklist-evidencias.md`](docs/checklist-evidencias.md).
5. Infraestructura destruida y verificada, sin ALB, NAT ni EBS huérfanos.

Para regenerar el PDF después de editar el informe o agregar capturas:

```powershell
python -m pip install markdown pypdf
.\docs\build-pdf.ps1
```

## 14. Video

**Pendiente de grabar.** El guion completo, con tiempos y comandos, está en [`docs/guion-video.md`](docs/guion-video.md). Al publicarlo, reemplaza este párrafo y el marcador `<ENLACE_AL_VIDEO>` de `docs/informe.md`.

---

Proyecto educativo · S09 AP7 · Andes Market · 2026
