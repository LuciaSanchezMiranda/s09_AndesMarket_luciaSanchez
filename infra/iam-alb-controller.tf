data "aws_iam_policy_document" "alb_controller_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer}:sub"
      values   = ["system:serviceaccount:kube-system:aws-load-balancer-controller"]
    }
  }
}

resource "aws_iam_policy" "alb_controller" {
  name        = "${local.name}-AWSLoadBalancerControllerIAMPolicy"
  description = "Permisos del AWS Load Balancer Controller (v3.7.1)"
  policy      = file("${path.module}/policies/aws-load-balancer-controller-iam-policy.json")
  tags        = local.tags
}

resource "aws_iam_role" "alb_controller" {
  name               = "${local.name}-aws-load-balancer-controller"
  description        = "IRSA del AWS Load Balancer Controller"
  assume_role_policy = data.aws_iam_policy_document.alb_controller_assume_role.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "alb_controller" {
  role       = aws_iam_role.alb_controller.name
  policy_arn = aws_iam_policy.alb_controller.arn
}
