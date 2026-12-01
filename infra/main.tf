terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}
provider "aws" { region = var.aws_region }
locals {
  name = "andes-eks-${var.student_slug}"
  tags = { Proyecto = "AP7", Alumno = var.student_name, ManagedBy = "Terraform" }
}
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.5.1"
  name = local.name
  cidr = "10.0.0.0/16"
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24"]
  public_subnets = ["10.0.101.0/24", "10.0.102.0/24"]
  enable_nat_gateway = true
  single_nat_gateway = true
  enable_dns_hostnames = true
  enable_dns_support = true
  public_subnet_tags = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
  tags = local.tags
  public_tags = local.tags
  private_tags = local.tags
}
data "aws_availability_zones" "available" { state = "available" }
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.26.0"
  name = local.name
  kubernetes_version = var.kubernetes_version
  vpc_id = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets
  endpoint_public_access = true
  endpoint_private_access = true
  enable_irsa = true
  enable_cluster_creator_admin_permissions = true
  authentication_mode = "API_AND_CONFIG_MAP"
  addons = {
    coredns = { most_recent = true }
    kube-proxy = { most_recent = true }
    vpc-cni = { most_recent = true }
  }
  eks_managed_node_groups = {
    default = {
      name = "andes-workers"
      instance_types = [var.node_instance_type]
      min_size = 1
      max_size = 3
      desired_size = 2
      subnet_ids = module.vpc.private_subnets
      labels = { role = "worker" }
    }
  }
  tags = local.tags
}
resource "aws_ecr_repository" "api" {
  name                 = "andes-market-api"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  image_scanning_configuration { scan_on_push = true }
  tags = local.tags
}
resource "aws_ecr_repository" "frontend" {
  name                 = "andes-market-frontend"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  image_scanning_configuration { scan_on_push = true }
  tags = local.tags
}

