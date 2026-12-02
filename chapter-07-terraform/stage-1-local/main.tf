###############################################################################
# Stage 1: Terraform on your laptop, no cloud account.
#
# The "cloud" here is Docker on your own computer. Terraform reads this file,
# builds the fraud API image from Chapter 06, and starts it as a container.
# The four commands are exactly the ones you will use in AWS later:
#   terraform init  -> terraform plan -> terraform apply -> terraform destroy
###############################################################################

terraform {
  required_version = ">= 1.6"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

# Talks to Docker Desktop (or Docker Engine) on this computer.
provider "docker" {}

# The image: Terraform runs `docker build` on Chapter 06's folder for you.
resource "docker_image" "fraud_api" {
  name = "zero2ai-fraud-api:${var.image_tag}"

  build {
    context = abspath("${path.module}/${var.app_source_dir}")
  }

  # Rebuild when any file in the app folder changes.
  triggers = {
    source_hash = sha1(join("", [
      for f in fileset("${path.module}/${var.app_source_dir}", "**") :
      filesha1("${path.module}/${var.app_source_dir}/${f}")
    ]))
  }
}

# The "server": one running container, like one EC2 instance in Stage 3.
resource "docker_container" "fraud_api" {
  name    = "zero2ai-ch07-fraud-api"
  image   = docker_image.fraud_api.image_id
  restart = "unless-stopped"

  ports {
    internal = 5000
    external = var.host_port
  }

  env = [
    "APP_VERSION=${var.image_tag}",
  ]

  # The same labels you will put on cloud resources as tags.
  labels {
    label = "project"
    value = "zero2ai"
  }
  labels {
    label = "chapter"
    value = "07"
  }
  labels {
    label = "managed-by"
    value = "terraform"
  }
}
