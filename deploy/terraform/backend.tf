# State is local for now. terraform.tfstate and .terraform/ are gitignored.
# Do not commit state: it will contain resource ids and, later, password material.
#
# Uncomment after the state bucket and lock table exist. Keep the bucket
# name on the same prefix, encryption on, and the key out of git history.
#
# terraform {
#   backend "s3" {
#     bucket         = "ci-darkhan-kunanbai-5372-tfstate"
#     key            = "qa-forum/terraform.tfstate"
#     region         = "us-east-1"
#     encrypt        = true
#     dynamodb_table = "ci-darkhan-kunanbai-5372-tflock"
#   }
# }
