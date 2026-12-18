terraform {
  backend "s3" {
    bucket       = "mlops-tfstate-econolic"
    key          = "eks/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true
  }
}
