output "bucket" {
  description = "The R2 bucket the backups are stored in"
  value = {
    name         = cloudflare_r2_bucket.backups.name
    jurisdiction = cloudflare_r2_bucket.backups.jurisdiction
  }
}
