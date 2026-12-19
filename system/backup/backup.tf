resource "cloudflare_r2_bucket" "backups" {
  account_id   = var.cloudflare_account_id
  name         = "backups"
  jurisdiction = "eu"
}

resource "cloudflare_r2_bucket_lifecycle" "backups" {
  account_id   = var.cloudflare_account_id
  bucket_name  = cloudflare_r2_bucket.backups.name
  jurisdiction = cloudflare_r2_bucket.backups.jurisdiction

  rules = [
    {
      id      = "Expire PostgreSQL backups after 30 days"
      enabled = true

      conditions = {
        prefix = "pg/"
      }

      delete_objects_transition = {
        condition = {
          type    = "Age"
          max_age = 30 * 24 * 60 * 60
        }
      }
    },
    {
      id      = "Expire docker volume backups after 30 days"
      enabled = true

      conditions = {
        prefix = "docker_volume/"
      }

      delete_objects_transition = {
        condition = {
          type    = "Age"
          max_age = 30 * 24 * 60 * 60
        }
      }
    },
    {
      id      = "Expire multipart uploads after 7 days"
      enabled = true

      conditions = {
        prefix = ""
      }

      abort_multipart_uploads_transition = {
        condition = {
          type    = "Age"
          max_age = 7 * 24 * 60 * 60
        }
      }
    }
  ]
}

locals {
  backup_runner_project = "code0-tech/infrastructure/backup-runner"
  backup_r2_permission  = "Workers R2 Storage Bucket Item Write"
}

data "gitlab_project_variable" "backup_age_recipient" {
  project = "code0-tech/secret-manager"
  key     = "AGE_RECIPIENT_BACKUP"
}

data "gitlab_project_variable" "cygnus_staging_sync_age_recipient" {
  project = "code0-tech/secret-manager"
  key     = "AGE_RECIPIENT_CYGNUS_STAGING_SYNC"
}

data "cloudflare_api_token_permission_groups_list" "r2_bucket_item_write" {
  name  = urlencode(local.backup_r2_permission)
  scope = "com.cloudflare.edge.r2.bucket"
}

resource "cloudflare_api_token" "backup_runner_r2" {
  name = "Code0 backup-runner-r2"

  policies = [{
    effect = "allow"
    permission_groups = [{
      id = one([
        for group in data.cloudflare_api_token_permission_groups_list.r2_bucket_item_write.result : group.id
        if group.name == local.backup_r2_permission
      ])
    }]
    resources = jsonencode({
      "com.cloudflare.edge.r2.bucket.${var.cloudflare_account_id}_${cloudflare_r2_bucket.backups.jurisdiction}_${cloudflare_r2_bucket.backups.name}" = "*"
    })
  }]
}

locals {
  backup_runner_variables = {
    RCLONE_CONFIG_R2_ACCESS_KEY_ID = {
      value  = sensitive(cloudflare_api_token.backup_runner_r2.id)
      masked = true
    }
    RCLONE_CONFIG_R2_SECRET_ACCESS_KEY = {
      value  = sensitive(sha256(cloudflare_api_token.backup_runner_r2.value))
      masked = true
    }
    RCLONE_CONFIG_R2_ENDPOINT = {
      value  = "https://${var.cloudflare_account_id}.${cloudflare_r2_bucket.backups.jurisdiction}.r2.cloudflarestorage.com"
      masked = false
    }
    AGE_RECIPIENT = {
      value  = data.gitlab_project_variable.backup_age_recipient.value
      masked = false
    }
    AGE_RECIPIENT_CYGNUS_STAGING_SYNC = {
      value  = data.gitlab_project_variable.cygnus_staging_sync_age_recipient.value
      masked = false
    }
  }
}

resource "gitlab_project_variable" "backup_runner" {
  for_each = local.backup_runner_variables

  project   = local.backup_runner_project
  key       = each.key
  value     = each.value.value
  masked    = each.value.masked
  protected = true
}

resource "gitlab_repository_file" "backup_runner_entrypoint" {
  project        = local.backup_runner_project
  branch         = "main"
  commit_message = "Update pipeline entrypoint"
  encoding       = "text"
  file_path      = ".gitlab-ci.yml"
  content        = <<-EOF
  include:
    - project: code0-tech/infrastructure/mensa
      ref: main
      file: pipelines/backup-runner/.gitlab-ci.yml
  EOF
}

resource "gitlab_repository_file" "backup_runner_tbot_otlp_tunnel" {
  project        = local.backup_runner_project
  branch         = "main"
  commit_message = "Update tbot OTLP tunnel config"
  encoding       = "text"
  file_path      = "tbot-otlp-tunnel.yaml"
  content        = file("${path.module}/../../pipelines/backup-runner/tbot-otlp-tunnel.yaml")
}

resource "gitlab_pipeline_schedule" "backup_runner" {
  project     = local.backup_runner_project
  description = "Run backups"
  ref         = "refs/heads/main"
  cron        = "0 1 * * *"
}
