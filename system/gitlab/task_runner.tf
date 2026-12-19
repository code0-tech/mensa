locals {
  task_runner_project = "code0-tech/infrastructure/task-runner"
  r2_read_permission  = "Workers R2 Storage Bucket Item Read"

  # Must match the environment in the Teleport provision token of the task
  cygnus_staging_sync_environment = "cygnus-staging-sync"
}

### cygnus-staging-sync

data "gitlab_project_secure_file" "cygnus_staging_sync_age_identity" {
  project = "code0-tech/secret-manager"
  name    = "backup-age-key.cygnus-staging-sync.txt"
}

data "cloudflare_api_token_permission_groups_list" "r2_bucket_item_read" {
  name  = urlencode(local.r2_read_permission)
  scope = "com.cloudflare.edge.r2.bucket"
}

resource "cloudflare_api_token" "cygnus_staging_sync_r2" {
  name = "Code0 cygnus-staging-sync-r2"

  policies = [{
    effect = "allow"
    permission_groups = [{
      id = one([
        for group in data.cloudflare_api_token_permission_groups_list.r2_bucket_item_read.result : group.id
        if group.name == local.r2_read_permission
      ])
    }]
    resources = jsonencode({
      "com.cloudflare.edge.r2.bucket.${var.cloudflare_account_id}_${var.backup_bucket.jurisdiction}_${var.backup_bucket.name}" = "*"
    })
  }]
}

locals {
  cygnus_staging_sync_variables = {
    AGE_IDENTITY_CYGNUS_STAGING_SYNC = {
      value         = sensitive(data.gitlab_project_secure_file.cygnus_staging_sync_age_identity.content)
      masked        = false
      variable_type = "file"
    }
    RCLONE_CONFIG_R2_ACCESS_KEY_ID = {
      value         = sensitive(cloudflare_api_token.cygnus_staging_sync_r2.id)
      masked        = true
      variable_type = "env_var"
    }
    RCLONE_CONFIG_R2_SECRET_ACCESS_KEY = {
      value         = sensitive(sha256(cloudflare_api_token.cygnus_staging_sync_r2.value))
      masked        = true
      variable_type = "env_var"
    }
    RCLONE_CONFIG_R2_ENDPOINT = {
      value         = "https://${var.cloudflare_account_id}.${var.backup_bucket.jurisdiction}.r2.cloudflarestorage.com"
      masked        = false
      variable_type = "env_var"
    }
  }
}

resource "gitlab_project_variable" "cygnus_staging_sync" {
  for_each = local.cygnus_staging_sync_variables

  project           = local.task_runner_project
  key               = each.key
  value             = each.value.value
  masked            = each.value.masked
  variable_type     = each.value.variable_type
  protected         = true
  environment_scope = local.cygnus_staging_sync_environment
}

resource "gitlab_pipeline_schedule" "cygnus_staging_sync" {
  project     = local.task_runner_project
  description = "Sync cygnus production to staging"
  ref         = "refs/heads/main"
  cron        = "0 2 * * *"
}

### Pipeline

resource "gitlab_repository_file" "task_runner_entrypoint" {
  project        = local.task_runner_project
  branch         = "main"
  commit_message = "Update pipeline entrypoint"
  encoding       = "text"
  file_path      = ".gitlab-ci.yml"
  content        = <<-EOF
  include:
    - project: code0-tech/infrastructure/mensa
      ref: main
      file: pipelines/task-runner/.gitlab-ci.yml
  EOF
}
