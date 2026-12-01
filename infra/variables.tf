variable "aws_region" {
  type    = string
  default = "us-east-1"
}
variable "student_name" {
  type    = string
  default = "Lucia Sanchez Miranda"
}
variable "student_slug" {
  type    = string
  default = "lucia-sanchez"
}
variable "kubernetes_version" {
  type    = string
  default = "1.37"
}
variable "node_instance_type" {
  type    = string
  default = "t3.small"
  validation {
    condition     = contains(["c7i-flex.large", "t3.small"], var.node_instance_type)
    error_message = "Usa solo c7i-flex.large o t3.small, como indica la consigna."
  }
}
