data "aws_iam_policy_document" "grafana_assume_role" {
  statement {
    sid     = "AllowGrafanaAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["grafana.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "grafana" {
  name               = "${local.name_prefix}-amg-role"
  assume_role_policy = data.aws_iam_policy_document.grafana_assume_role.json

  tags = {
    Name = "${local.name_prefix}-amg-role"
  }
}

data "aws_iam_policy_document" "grafana_amp" {
  count = var.amp.enabled ? 1 : 0

  statement {
    sid    = "AllowListPrometheusWorkspaces"
    effect = "Allow"
    actions = [
      "aps:ListWorkspaces"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowReadPrometheusWorkspace"
    effect = "Allow"
    actions = [
      "aps:DescribeWorkspace",
      "aps:QueryMetrics",
      "aps:GetLabels",
      "aps:GetSeries",
      "aps:GetMetricMetadata"
    ]
    resources = [aws_prometheus_workspace.this[0].arn]
  }
}

resource "aws_iam_role_policy" "grafana_amp" {
  count = var.amp.enabled ? 1 : 0

  name   = "${local.name_prefix}-amg-amp-read"
  role   = aws_iam_role.grafana.id
  policy = data.aws_iam_policy_document.grafana_amp[0].json
}

data "aws_iam_policy_document" "grafana_cloudwatch" {
  statement {
    sid    = "AllowReadingMetricsFromCloudWatch"
    effect = "Allow"
    actions = [
      "cloudwatch:DescribeAlarmsForMetric",
      "cloudwatch:DescribeAlarmHistory",
      "cloudwatch:DescribeAlarms",
      "cloudwatch:ListMetrics",
      "cloudwatch:GetMetricData",
      "cloudwatch:GetInsightRuleReport"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowReadingLogsFromCloudWatch"
    effect = "Allow"
    actions = [
      "logs:DescribeLogGroups",
      "logs:GetLogGroupFields",
      "logs:StartQuery",
      "logs:StopQuery",
      "logs:GetQueryResults",
      "logs:GetLogEvents"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowReadingTagsInstancesRegionsFromEC2"
    effect = "Allow"
    actions = [
      "ec2:DescribeTags",
      "ec2:DescribeInstances",
      "ec2:DescribeRegions"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "AllowReadingResourcesForTags"
    effect = "Allow"
    actions = [
      "tag:GetResources"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "grafana_cloudwatch" {
  name   = "${local.name_prefix}-amg-cloudwatch-read"
  role   = aws_iam_role.grafana.id
  policy = data.aws_iam_policy_document.grafana_cloudwatch.json
}
