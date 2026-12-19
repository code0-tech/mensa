variable "cloudflare_account_id" {
  type      = string
  sensitive = true
}

variable "backup_bucket" {
  type = object({
    name         = string
    jurisdiction = string
  })
  description = "The R2 bucket the backups are stored in"
}
