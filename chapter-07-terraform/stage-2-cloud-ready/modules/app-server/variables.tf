variable "name" {
  description = "Name for the server and everything that belongs to it, e.g. zero2ai-ch07-dev."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]{3,40}$", var.name))
    error_message = "Use 3-40 lowercase letters, numbers, or dashes."
  }
}

variable "vpc_id" {
  description = "Network the server lives in."
  type        = string
}

variable "subnet_id" {
  description = "Subnet the server lives in. Null lets AWS pick one in the network."
  type        = string
  default     = null
}

variable "instance_type" {
  description = "Server size. t3.micro is Free Tier eligible."
  type        = string
  default     = "t3.micro"
}

variable "root_volume_size_gb" {
  description = "Disk size in GB. Amazon Linux 2023 needs at least 8."
  type        = number
  default     = 10

  validation {
    condition     = var.root_volume_size_gb >= 8 && var.root_volume_size_gb <= 100
    error_message = "Use between 8 and 100 GB."
  }
}

variable "ami_name_filter" {
  description = "Image name pattern to search for."
  type        = string
  default     = "al2023-ami-2023.*-x86_64"
}

variable "ami_owners" {
  description = "Who publishes the image."
  type        = list(string)
  default     = ["amazon"]
}

variable "allowed_http_cidrs" {
  description = "Addresses allowed to reach port 80, e.g. [\"203.0.113.10/32\"]. Never 0.0.0.0/0 in this chapter."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.allowed_http_cidrs : can(cidrhost(c, 0))])
    error_message = "Each entry must be a CIDR like 203.0.113.10/32."
  }
}

variable "app_repo_url" {
  description = "Public Git repository that holds the app to run."
  type        = string
  default     = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer.git"
}

variable "app_repo_ref" {
  description = "Branch or tag to check out. Pin a tag (e.g. v0.7.0) for repeatable builds."
  type        = string
  default     = "main"
}

variable "app_dir" {
  description = "Folder inside the repository that holds the Dockerfile."
  type        = string
  default     = "chapter-06-docker"
}

variable "app_version" {
  description = "Version label passed to the app as APP_VERSION."
  type        = string
  default     = "ch07"
}

variable "detailed_monitoring" {
  description = "1-minute CloudWatch metrics instead of 5-minute. Small extra cost. Stage 4 turns it on."
  type        = bool
  default     = false
}

variable "termination_protection" {
  description = "Block accidental deletes from the console or API. Stage 4 turns it on for prod."
  type        = bool
  default     = false
}
