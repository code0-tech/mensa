locals {
  action_version = "0.0.0-experimental-3110890925-74bc6b9fd657508ded2f333c19efac4ceed83cf4"

  actions = [
    "ai",
    "cron",
    "discord",
    "github",
    "mcp",
    "smtp",
    "twilio",
  ]
}

data "docker_registry_image" "codezero_rest_action" {
  name = "ghcr.io/code0-tech/centaurus/ci-builds/rest-action:${local.action_version}"
}

module "codezero_rest_action" {
  source = "../../modules/docker/codezero-action"

  identifier = "rest"
  aquila_url = "codezero-aquila:8081"
  image = {
    name          = data.docker_registry_image.codezero_rest_action.name
    sha256_digest = data.docker_registry_image.codezero_rest_action.sha256_digest
  }

  additional_envs = [
    "VIRTUAL_HOST=rest-staging.codezero.build",
    "VIRTUAL_PORT=8080",
    "EXTERNAL_HTTP_SERVER_HOST=rest-staging.codezero.build",
    "EXTERNAL_HTTP_SERVER_PORT=443",
    "HTTPS_CONFIGURED=true",
  ]
  docker_networks = [
    module.proxy.docker_proxy_network_name,
    module.codezero.aquila_network.name,
  ]
}

data "docker_registry_image" "codezero_action" {
  for_each = toset(local.actions)

  name = "ghcr.io/code0-tech/centaurus/ci-builds/${each.value}-action:${local.action_version}"
}

module "codezero_action" {
  for_each = toset(local.actions)

  source = "../../modules/docker/codezero-action"

  identifier = each.value
  aquila_url = "codezero-aquila:8081"
  image = {
    name          = data.docker_registry_image.codezero_action[each.value].name
    sha256_digest = data.docker_registry_image.codezero_action[each.value].sha256_digest
  }

  docker_networks = [
    module.codezero.aquila_network.name,
  ]
}
