data "aws_caller_identity" "current" {}

locals {
  account  = data.aws_caller_identity.current.account_id
  prefix   = "${var.name}-${var.environment}"
  issuer   = "token.actions.githubusercontent.com"
  provider = "arn:aws:iam::${local.account}:oidc-provider/${local.issuer}"

  bucket     = "arn:aws:s3:::${var.name}-tfstate-${local.account}"
  repository = "arn:aws:ecr:${var.region}:${local.account}:repository/${var.name}"
  app_roles  = "arn:aws:iam::${local.account}:role/${local.prefix}-*"

  # Who may use each role. GitHub signs these claims; a workflow cannot choose them.
  trust = {
    # Any pull request from a branch of this repository.
    plan = { sub = "${var.github_subject}:pull_request" }
    # Workflows running on main.
    release = { sub = "${var.github_subject}:ref:refs/heads/main" }
    # Jobs that were approved in the GitHub environment, and only from main.
    deploy = {
      sub = "${var.github_subject}:environment:${var.environment}"
      ref = "refs/heads/main"
    }
  }
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_oidc_provider ? 1 : 0
  url            = "https://${local.issuer}"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "github" {
  for_each             = local.trust
  name                 = "${var.name}-github-${each.key}"
  max_session_duration = 3600

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = local.provider }
      Condition = {
        StringEquals = merge(
          { "${local.issuer}:aud" = "sts.amazonaws.com" },
          { for claim, value in each.value : "${local.issuer}:${claim}" => value },
        )
      }
    }]
  })

  depends_on = [aws_iam_openid_connect_provider.github]
}

resource "aws_iam_role_policy_attachment" "read" {
  for_each   = aws_iam_role.github
  role       = each.value.name
  policy_arn = aws_iam_policy.read.arn
}

resource "aws_iam_role_policy" "release" {
  name   = "push-image-and-save-plan"
  role   = aws_iam_role.github["release"].id
  policy = local.release_policy
}

resource "aws_iam_role_policy" "deploy" {
  name   = "deploy"
  role   = aws_iam_role.github["deploy"].id
  policy = local.deploy_policy
}

# Saved plans are only useful until the next deploy.
resource "aws_s3_bucket_lifecycle_configuration" "plans" {
  bucket = "${var.name}-tfstate-${local.account}"

  rule {
    id     = "expire-plans"
    status = "Enabled"

    filter {
      prefix = "plans/"
    }

    expiration {
      days = 7
    }

    noncurrent_version_expiration {
      noncurrent_days = 1
    }
  }
}
