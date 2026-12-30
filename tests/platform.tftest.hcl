# Plans against a mocked AWS provider: no account, credentials or cost.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["eu-central-1a", "eu-central-1b", "eu-central-1c"] }
  }
}

variables {
  container_image = "example.com/notes:v1"
}

run "demo_defaults" {
  command = plan

  assert {
    condition     = module.network.nat_gateway_count == 1
    error_message = "The default should use one shared NAT gateway."
  }

  assert {
    condition     = module.service.assigns_public_ip == false
    error_message = "Tasks must not get public addresses."
  }

  assert {
    condition     = module.service.http_action == "forward" && module.service.https_listener_count == 0
    error_message = "Without a certificate, HTTP should serve the app."
  }
}

run "production_settings" {
  command = plan

  variables {
    environment     = "prod"
    az_count        = 3
    nat_per_az      = true
    certificate_arn = "arn:aws:acm:eu-central-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition     = module.network.nat_gateway_count == 3
    error_message = "Expected one NAT gateway per zone."
  }

  assert {
    condition     = module.service.http_action == "redirect" && module.service.https_listener_count == 1
    error_message = "With a certificate, HTTP must redirect to HTTPS."
  }
}

run "rejects_single_zone" {
  command = plan

  variables {
    az_count = 1
  }

  expect_failures = [var.az_count]
}
