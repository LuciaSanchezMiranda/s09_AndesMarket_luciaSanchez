# Andes Market · S09 AP7

Proyecto individual para la práctica calificada de despliegue de infraestructura Kubernetes en AWS.

## Componentes

- `apps/frontend`: catálogo web estático en Nginx, ejecutado como usuario no root.
- `apps/api`: API REST Node.js con `GET /api/products`, `POST /api/products`, `/health` y `/api/version`.
- PostgreSQL persistente mediante StatefulSet/PVC en Kubernetes.
- `infra/`: Terraform para VPC y EKS en `us-east-1`, dos AZ y un NAT Gateway.
- `k8s/`: recursos para namespace, DB, API, frontend, HPA e Ingress ALB.
- `.github/workflows/`: pipeline de API usando OIDC (requiere crear el rol IAM y configurar `AWS_ROLE_ARN` en GitHub).

## Prueba local primero

Requiere Docker Desktop con Docker Compose. Copia `.env.example` como `.env`, cambia la clave local y ejecuta:

```powershell
Copy-Item .env.example .env
docker compose up --build
```

Abre `http://localhost:8081`. Para borrar los contenedores y la base local: `docker compose down -v`. El `.env` no se versiona.

## AWS / EKS

La infraestructura usa `t3.small`, la única opción seleccionada entre los tipos permitidos por la consigna, Kubernetes 1.37 en soporte estándar y un único NAT Gateway. Revisa cuotas, créditos y presupuesto antes de aplicar Terraform: EKS y red generan cargos mientras estén activos.

```bash
cd infra
terraform init
terraform plan
terraform apply
```

No aplicar todavía sin comprobar cuenta, cuota EC2, presupuesto y conectividad. El procedimiento guiado para ECR, IRSA del Load Balancer Controller, despliegue y destrucción se documentará aquí.

## Secretos de Kubernetes

Crear el Secret de base de datos fuera de Git (reemplaza el marcador por una clave segura):

```bash
kubectl create secret generic db-credentials -n andes-prod --from-literal=password='<CLAVE_SEGURA>'
```

No guardar la clave en manifiestos ni en el repositorio.

## Limpieza

Al terminar cada jornada ejecuta `terraform destroy` desde `infra/` y verifica que no queden ALB, NAT Gateway ni volúmenes EBS huérfanos.

## Video

Pendiente de grabar: recorrido del ALB, prueba del HPA y explicación del pipeline. Agregar el enlace aquí al finalizar.

