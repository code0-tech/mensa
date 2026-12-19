terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "5.29.0"
    }
    gitlab = {
      source = "gitlabhq/gitlab"
      version = "19.5.0"
    }
  }
}

module "runner_support_main" {
  source = "../../modules/gitlab/runner_support_webhook"

  for_each = toset([
    "code0-tech/development/crater",
    "code0-tech/development/sagittarius",
    "code0-tech/development/reticulum",
    "code0-tech/development/centaurus",
  ])

  project = each.value
  runner_type = "runner-support"
}

module "runner_support_infra" {
  source = "../../modules/gitlab/runner_support_webhook"

  for_each = toset([
  ])

  project = each.value
  runner_type = "runner-support-infra"
}

module "runner_support_arm" {
  source = "../../modules/gitlab/runner_support_webhook"

  for_each = toset([
    "code0-tech/development/reticulum",
    "code0-tech/development/centaurus",
  ])

  project = each.value
  runner_type = "runner-support-arm"
}
