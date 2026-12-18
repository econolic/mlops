data "terraform_remote_state" "vpc" {
  backend = "s3"

  config = merge(
    {
      bucket = var.state_bucket
      key    = var.vpc_state_key
      region = var.aws_region
    },
    var.aws_profile != null ? { profile = var.aws_profile } : {}
  )
}
