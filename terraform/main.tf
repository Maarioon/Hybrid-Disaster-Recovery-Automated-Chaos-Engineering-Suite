provider "aws" {
  region = "us-east-1"
}

provider "aws" {
  alias  = "dr"
  region = "us-west-2"
}

resource "aws_customer_gateway" "onprem" {
  bgp_asn    = 65000
  ip_address = "203.0.113.12"
  type       = "ipsec.1"
}

resource "aws_vpc" "main" {
  cidr_block = "10.10.0.0/16"
}

resource "aws_vpn_gateway" "vgw" {
  vpc_id = aws_vpc.main.id
}

resource "aws_vpn_connection" "onprem" {
  customer_gateway_id = aws_customer_gateway.onprem.id
  vpn_gateway_id      = aws_vpn_gateway.vgw.id
  type                = "ipsec.1"
  static_routes_only  = true
}

resource "aws_backup_vault" "primary" {
  name = "primary"
}

resource "aws_backup_vault" "dr" {
  provider = aws.dr
  name     = "dr"
}

resource "aws_backup_plan" "daily" {
  name = "daily-with-dr-copy"
  rule {
    rule_name         = "daily"
    target_vault_name = aws_backup_vault.primary.name
    schedule          = "cron(0 5 * * ? *)"
    lifecycle {
      delete_after = 35
    }
    copy_action {
      destination_vault_arn = aws_backup_vault.dr.arn
      lifecycle {
        delete_after = 35
      }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "stop" {
  alarm_name          = "chaos-stop-condition"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 1
  threshold           = 50
  comparison_operator = "GreaterThanThreshold"
}

data "aws_iam_policy_document" "fis" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["fis.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "fis" {
  name               = "chaos-fis"
  assume_role_policy = data.aws_iam_policy_document.fis.json
}

resource "aws_fis_experiment_template" "latency" {
  description = "Terminate 25 percent of tagged instances"
  role_arn    = aws_iam_role.fis.arn
  stop_condition {
    source = "aws:cloudwatch:alarm"
    value  = aws_cloudwatch_metric_alarm.stop.arn
  }
  action {
    name      = "terminate"
    action_id = "aws:ec2:terminate-instances"
    target {
      key   = "Instances"
      value = "tagged"
    }
  }
  target {
    name           = "tagged"
    resource_type  = "aws:ec2:instance"
    selection_mode = "PERCENT(25)"
    resource_tag {
      key   = "chaos-eligible"
      value = "true"
    }
  }
}
