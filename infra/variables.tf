variable "aws_region" {
  description = "Región de AWS donde se crea el clúster."
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "Nombre del clúster EKS. Si se omite se usa andes-eks-<student_slug>."
  type        = string
  default     = null

  validation {
    condition     = var.cluster_name == null || can(regex("^[a-zA-Z][a-zA-Z0-9-]{2,39}$", var.cluster_name))
    error_message = "cluster_name debe empezar con letra, tener entre 3 y 40 caracteres y usar solo letras, números y guiones."
  }
}

variable "student_name" {
  description = "Nombre completo del alumno para las etiquetas y el informe."
  type        = string
  default     = "Lucia Sanchez Miranda"
}

variable "student_slug" {
  description = "Identificador corto del alumno usado en nombres de recursos."
  type        = string
  default     = "lucia-sanchez"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.student_slug))
    error_message = "student_slug solo puede contener minúsculas, números y guiones."
  }
}

variable "kubernetes_version" {
  description = "Versión de Kubernetes soportada por EKS. A dic-2026: 1.37, 1.36, 1.35 o 1.34."
  type        = string
  default     = "1.37"

  validation {
    condition     = can(regex("^1\\.(3[4-9]|[4-9][0-9])$", var.kubernetes_version))
    error_message = "Usa una versión de Kubernetes 1.34 o superior con soporte estándar en EKS."
  }
}

variable "node_instance_type" {
  description = "Tipo de instancia de los nodos. La consigna solo permite c7i-flex.large o t3.small."
  type        = string
  default     = "t3.small"

  validation {
    condition     = contains(["c7i-flex.large", "t3.small"], var.node_instance_type)
    error_message = "Usa solo c7i-flex.large o t3.small, como indica la consigna."
  }
}

variable "node_capacity_type" {
  description = "ON_DEMAND para la entrega; SPOT reduce costo pero puede interrumpir nodos."
  type        = string
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "node_capacity_type debe ser ON_DEMAND o SPOT."
  }
}

variable "node_min_size" {
  description = "Mínimo de nodos del managed node group."
  type        = number
  default     = 1

  validation {
    condition     = var.node_min_size >= 1 && var.node_min_size <= 3
    error_message = "node_min_size debe estar entre 1 y 3."
  }
}

variable "node_desired_size" {
  description = "Nodos deseados al crear el node group."
  type        = number
  default     = 2

  validation {
    condition     = var.node_desired_size >= 1 && var.node_desired_size <= 3
    error_message = "node_desired_size debe estar entre 1 y 3."
  }
}

variable "node_max_size" {
  description = "Máximo de nodos del managed node group."
  type        = number
  default     = 3

  validation {
    condition     = var.node_max_size >= 1 && var.node_max_size <= 3
    error_message = "node_max_size debe estar entre 1 y 3."
  }
}

variable "node_disk_size" {
  description = "Tamaño en GiB del disco raíz de cada nodo."
  type        = number
  default     = 20

  validation {
    condition     = var.node_disk_size >= 20 && var.node_disk_size <= 100
    error_message = "node_disk_size debe estar entre 20 y 100 GiB."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "CIDR autorizados para el endpoint público de EKS. Restríngelo a tu IP para mayor seguridad."
  type        = list(string)
  default     = ["0.0.0.0/0"]

  validation {
    condition     = length(var.cluster_endpoint_public_access_cidrs) > 0
    error_message = "Debes indicar al menos un CIDR."
  }
}

variable "github_repository" {
  description = "Repositorio de GitHub (owner/repo) autorizado a asumir el rol OIDC del pipeline."
  type        = string
  default     = "LuciaSanchezMiranda/s09_AndesMarket_luciaSanchez"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository debe tener el formato owner/repo."
  }
}

variable "create_github_oidc_provider" {
  description = "true crea el proveedor OIDC de GitHub. Pon false si la cuenta ya lo tiene."
  type        = bool
  default     = true
}

variable "github_oidc_thumbprint" {
  description = "Huella del certificado raíz de token.actions.githubusercontent.com."
  type        = string
  default     = "6938fd4d98bab03faadb97b34396831e3780aea1"
}

variable "budget_email" {
  description = "Correo que recibe las alertas del AWS Budget. Déjalo vacío solo si no quieres crear el presupuesto."
  type        = string
  default     = ""

  validation {
    condition     = var.budget_email == "" || can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_email))
    error_message = "budget_email debe ser un correo válido o quedar vacío."
  }
}

variable "budget_limit_usd" {
  description = "Límite mensual del AWS Budget en USD."
  type        = number
  default     = 10

  validation {
    condition     = var.budget_limit_usd > 0
    error_message = "budget_limit_usd debe ser mayor que cero."
  }
}

variable "enable_container_insights" {
  description = "Instala el addon amazon-cloudwatch-observability para enviar logs y métricas a CloudWatch."
  type        = bool
  default     = true
}
