# Checks who may use each role, against a mocked AWS provider.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_resource "aws_iam_policy" {
    defaults = { arn = "arn:aws:iam::123456789012:policy/mock" }
  }
}

variables {
  github_subject = "repo:octo@1/app@2"
}

run "each_role_accepts_one_subject" {
  command = apply

  assert {
    condition = {
      for key, role in aws_iam_role.github :
      key => jsondecode(role.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"]
      } == {
      plan    = "repo:octo@1/app@2:pull_request"
      release = "repo:octo@1/app@2:ref:refs/heads/main"
      deploy  = "repo:octo@1/app@2:environment:dev"
    }
    error_message = "A role trusts the wrong subject."
  }

  assert {
    condition     = jsondecode(aws_iam_role.github["deploy"].assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:ref"] == "refs/heads/main"
    error_message = "Only main may deploy."
  }

  assert {
    condition = alltrue([
      for role in aws_iam_role.github :
      jsondecode(role.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:aud"] == "sts.amazonaws.com"
    ])
    error_message = "Every role must check the audience."
  }

  assert {
    condition     = !strcontains(aws_iam_role_policy.deploy.policy, "role/notes-*") && !strcontains(aws_iam_role_policy.deploy.policy, "iam:*")
    error_message = "The deploy role must not be able to change the pipeline's own roles."
  }

  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement :
      try(s.Condition.StringEquals["iam:PermissionsBoundary"], null) != null
      if contains(flatten([s.Action]), "iam:CreateRole") || contains(flatten([s.Action]), "iam:PutRolePolicy")
    ])
    error_message = "New roles must carry the permissions boundary."
  }
}

run "rejects_wildcard_subject" {
  command = plan

  variables {
    github_subject = "repo:octo/*"
  }

  expect_failures = [var.github_subject]
}
