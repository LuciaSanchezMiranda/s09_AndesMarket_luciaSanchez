# Infraestructura Terraform

Crea la red, el clúster EKS, los repositorios ECR y los roles de identidad de la práctica en `us-east-1`.

## Recursos principales

| Archivo | Recursos |
|---|---|
| `main.tf` | VPC, EKS, node group, ECR, lifecycle policies |
| `iam-ebs-csi.tf` | Rol IRSA y addon del driver EBS CSI |
| `iam-alb-controller.tf` | Política y rol IRSA del AWS Load Balancer Controller |
| `iam-github-actions.tf` | Proveedor OIDC de GitHub, rol, políticas y access entry de EKS |
| `observability.tf` | Rol IRSA y addon `amazon-cloudwatch-observability` |
| `budget.tf` | AWS Budget mensual y alertas por correo |
| `versions.tf` | Versiones de Terraform y del provider AWS |
| `outputs.tf` | Nombres, ARNs y comandos para los scripts |

## Uso

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
# Edita budget_email, github_repository y, opcionalmente, tu IP pública.
terraform init
terraform plan -out=tfplan
terraform apply tfplan
terraform output
```

Guarda `terraform.tfvars` y el estado fuera de Git. Este repositorio usa estado local por simplicidad; para trabajo en equipo configura un backend S3 con bloqueo.

## Salidas útiles

```powershell
terraform output -raw cluster_name
terraform output -raw configure_kubectl_command
terraform output -raw aws_load_balancer_controller_role_arn
terraform output -raw github_actions_role_arn
terraform output -raw api_ecr_repository_url
terraform output -raw frontend_ecr_repository_url
```

`github_actions_role_arn` se guarda en GitHub como secreto `AWS_ROLE_ARN`.

## Destrucción

```powershell
# Primero elimina el Ingress para que el controlador borre el ALB.
kubectl -n andes-prod delete ingress andes-market

terraform destroy
```

Si el ALB todavía existe, espera unos minutos y reintenta. Al final ejecuta `scripts/destroy-check.ps1` para revisar ALB, NAT y volúmenes EBS huérfanos.

## Notas

- Un solo NAT Gateway para reducir costos; no ofrece alta disponibilidad de salida.
- Los nodos usan subredes privadas y el endpoint de EKS es público (restringible por CIDR).
- Si la cuenta ya tiene el proveedor OIDC de GitHub, define `create_github_oidc_provider = false`.
- El presupuesto solo se crea si `budget_email` tiene un correo válido.
