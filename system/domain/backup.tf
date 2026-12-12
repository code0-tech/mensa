resource "cloudflare_r2_bucket" "backups" {
  account_id   = var.cloudflare_account_id
  name         = "backups"
  jurisdiction = "eu"
}
