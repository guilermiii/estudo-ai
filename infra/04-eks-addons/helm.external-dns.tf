data "aws_iam_policy_document" "external_dns_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_host}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_host}:sub"
      values   = ["system:serviceaccount:${var.helm_charts.external_dns.namespace}:external-dns"]
    }
  }
}

data "aws_iam_policy_document" "external_dns" {
  statement {
    sid       = "ChangeRoute53RecordsScopedToHostedZone"
    effect    = "Allow"
    actions   = ["route53:ChangeResourceRecordSets"]
    resources = ["arn:${local.partition}:route53:::hostedzone/${local.route53_zone_id}"]
  }

  statement {
    sid    = "ListRoute53ZonesAndRecords"
    effect = "Allow"
    actions = [
      "route53:ListHostedZones",
      "route53:ListResourceRecordSets",
      "route53:ListTagsForResource"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role" "external_dns" {
  name               = "${local.cluster_name}-external-dns-irsa"
  assume_role_policy = data.aws_iam_policy_document.external_dns_assume.json

  tags = {
    Name = "${local.cluster_name}-external-dns-irsa"
  }
}

resource "aws_iam_policy" "external_dns" {
  name        = "${local.cluster_name}-external-dns-policy"
  description = "Política IAM de menor privilégio para External DNS restrita à hosted zone eks.devopsnanuvem.com"
  policy      = data.aws_iam_policy_document.external_dns.json

  tags = {
    Name = "${local.cluster_name}-external-dns-policy"
  }
}

resource "aws_iam_role_policy_attachment" "external_dns" {
  role       = aws_iam_role.external_dns.name
  policy_arn = aws_iam_policy.external_dns.arn
}

resource "helm_release" "external_dns" {
  name       = "external-dns"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  version    = var.helm_charts.external_dns.chart_version
  namespace  = var.helm_charts.external_dns.namespace
  wait       = var.helm_charts.wait_for_ready

  set = [
    {
      name  = "provider.name"
      value = "aws"
    },
    {
      name  = "env[0].name"
      value = "AWS_DEFAULT_REGION"
    },
    {
      name  = "env[0].value"
      value = var.aws.region
    },
    {
      name  = "domainFilters[0]"
      value = var.helm_charts.external_dns.domain_filter
    },
    {
      name  = "policy"
      value = var.helm_charts.external_dns.policy
    },
    {
      name  = "txtOwnerId"
      value = local.cluster_name
    },
    {
      name  = "serviceAccount.create"
      value = "true"
    },
    {
      name  = "serviceAccount.name"
      value = "external-dns"
    },
    {
      name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
      value = aws_iam_role.external_dns.arn
    }
  ]

  depends_on = [
    aws_iam_role_policy_attachment.external_dns,
    aws_eks_addon.vpc_cni
  ]
}
