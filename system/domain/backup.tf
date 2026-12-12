resource "cloudflare_r2_bucket" "backups" {
  account_id   = var.cloudflare_account_id
  name         = "backups"
  jurisdiction = "eu"
}

locals {
  backup_runner_project = "code0-tech/infrastructure/backup-runner"
  backup_r2_permission  = "Workers R2 Storage Bucket Item Write"
}

data "gitlab_project_variable" "backup_age_recipient" {
  project = "code0-tech/secret-manager"
  key     = "AGE_RECIPIENT_BACKUP"
}

data "cloudflare_api_token_permission_groups_list" "r2_bucket_item_write" {
  name  = urlencode(local.backup_r2_permission)
  scope = "com.cloudflare.edge.r2.bucket"
}

resource "cloudflare_api_token" "backup_runner_r2" {
  name = "backup-runner-r2"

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
