terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "4.7.0"
    }
  }
}

resource "random_password" "action_token" {
  length = 32
  special = false
}

resource "docker_image" "image" {
  name          = var.image.name
  pull_triggers = [var.image.sha256_digest]
}

resource "docker_container" "container" {
  //noinspection HILUnresolvedReference
  image   = docker_image.image.image_id
  name    = "${var.docker_name_prefix}${var.identifier}-action"
  restart = "unless-stopped"

  env = concat([
    # Rust actions
    "HERCULES_AQUILA_URL=${var.aquila_url}",
    "HERCULES_AUTH_TOKEN=${random_password.action_token.result}",
    "HERCULES_ACTION_ID=${var.identifier}",
    # Node actions
    "AQUILA_URL=${var.aquila_url}",
    "AUTH_TOKEN=${random_password.action_token.result}",
    "ACTION_ID=${var.identifier}",
  ], var.additional_envs)

  log_driver = "fluentd"
  log_opts = {
    fluentd-address              = "localhost:24224"
    fluentd-async                = "true"
    fluentd-sub-second-precision = "true"
    tag                          = "${var.identifier}-action"
  }

  dynamic "networks_advanced" {
    for_each = compact(var.docker_networks)
    content {
      name = networks_advanced.value
    }
  }
}
