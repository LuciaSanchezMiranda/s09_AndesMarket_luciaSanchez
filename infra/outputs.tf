output "cluster_name" {
  description = "Nombre del clúster EKS."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Endpoint del API server de EKS."
  value       = module.eks.cluster_endpoint
}

output "cluster_arn" {
  description = "ARN del clúster EKS."
  value       = module.eks.cluster_arn
}

output "cluster_oidc_issuer_url" {
  description = "Issuer OIDC del clúster (base de IRSA)."
  value       = module.eks.cluster_oidc_issuer_url
}

output "vpc_id" {
  description = "ID de la VPC."
  value       = module.vpc.vpc_id
}

output "public_subnets" {
  description = "Subredes públicas para el ALB y el NAT Gateway."
  value       = module.vpc.public_subnets
}

output "private_subnets" {
  description = "Subredes privadas para nodos, pods y base de datos."
  value       = module.vpc.private_subnets
}

output "ecr_registry" {
  description = "Registro ECR de la cuenta."
  value       = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
}

output "api_ecr_repository_url" {
  description = "URL del repositorio ECR de la API."
  value       = aws_ecr_repository.api.repository_url
}

output "frontend_ecr_repository_url" {
  description = "URL del repositorio ECR del frontend."
  value       = aws_ecr_repository.frontend.repository_url
}

output "aws_load_balancer_controller_role_arn" {
  description = "ARN del rol IRSA que usa el AWS Load Balancer Controller."
  value       = aws_iam_role.alb_controller.arn
}

output "github_actions_role_arn" {
  description = "ARN del rol OIDC que debe guardarse como secreto AWS_ROLE_ARN en GitHub."
  value       = aws_iam_role.github_actions.arn
}

output "configure_kubectl_command" {
  description = "Comando para configurar kubectl localmente."
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "cloudwatch_cluster_log_group" {
  description = "Log group de los logs del plano de control de EKS."
  value       = "/aws/eks/${module.eks.cluster_name}/cluster"
}

output "cloudwatch_application_log_group" {
  description = "Log group de los logs de contenedores (Container Insights)."
  value       = var.enable_container_insights ? "/aws/containerinsights/${module.eks.cluster_name}/application" : null
}
