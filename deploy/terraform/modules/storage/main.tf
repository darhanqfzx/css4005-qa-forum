locals {
  buckets = {
    files   = "${var.prefix}-files"
    backups = "${var.prefix}-backups"
  }
}

# The aws_s3_bucket resource always calls s3:GetBucketObjectLockConfiguration, which the
# AWS Academy Learner Lab service control policy denies. The bucket itself is therefore
# created and deleted with the AWS CLI; every setting below still uses the normal
# aws_s3_bucket_* resources. On destroy the script also removes all object versions.
resource "terraform_data" "bucket" {
  for_each = local.buckets

  input = {
    name   = each.value
    script = abspath("${path.module}/../../../scripts/s3-bucket.sh")
  }

  provisioner "local-exec" {
    command = "${self.input.script} create ${self.input.name} ${var.prefix}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "${self.input.script} destroy ${self.input.name}"
  }
}

resource "aws_s3_bucket_versioning" "this" {
  for_each = terraform_data.bucket

  bucket = each.value.input.name

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each = terraform_data.bucket

  bucket = each.value.input.name

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = terraform_data.bucket

  bucket = each.value.input.name

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  for_each = terraform_data.bucket

  bucket = each.value.input.name

  rule {
    id     = "${each.key}-retention"
    status = "Enabled"

    filter {}

    dynamic "transition" {
      for_each = each.key == "files" ? [1] : []

      content {
        days          = 30
        storage_class = "STANDARD_IA"
      }
    }

    dynamic "expiration" {
      for_each = each.key == "backups" ? [1] : []

      content {
        days = var.backup_retention_days
      }
    }

    noncurrent_version_expiration {
      noncurrent_days = var.backup_retention_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

resource "aws_ecr_repository" "app" {
  name                 = "${var.prefix}-app"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name    = "${var.prefix}-app"
    Project = var.prefix
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep the last 10 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
