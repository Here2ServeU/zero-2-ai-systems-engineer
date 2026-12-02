variable "name" {
  description = "Prefix for every resource, e.g. zero2ai-ch08-dev."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.name))
    error_message = "Use 3-24 lowercase letters, numbers, or dashes (load balancer names are short)."
  }
}

variable "vpc_id" {
  description = "VPC from the network module."
  type        = string
}

variable "alb_subnet_ids" {
  description = "Public subnets for the load balancer (one per AZ, at least two)."
  type        = list(string)

  validation {
    condition     = length(var.alb_subnet_ids) >= 2
    error_message = "A load balancer needs subnets in at least two AZs."
  }
}

variable "app_subnet_ids" {
  description = "Subnets for the servers: public in dev (no NAT), private in prod."
  type        = list(string)
}

variable "allowed_http_cidrs" {
  description = "Who may reach the load balancer, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.allowed_http_cidrs : can(cidrhost(c, 0))])
    error_message = "Each entry must be a CIDR like 203.0.113.10/32."
  }
}

variable "tags" {
  description = "Tags for the servers and their disks (launch templates don't inherit provider default tags)."
  type        = map(string)
  default     = {}
}

variable "instance_type" {
  description = "Server size."
  type        = string
  default     = "t3.micro"
}

variable "min_size" {
  description = "Fewest servers, ever."
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Most servers, ever (caps your bill)."
  type        = number
  default     = 3
}

variable "desired_capacity" {
  description = "Servers to run right now."
  type        = number
  default     = 2
}

variable "health_check_grace_seconds" {
  description = "Seconds a new server gets to boot and build before its health counts. Building from Git takes a few minutes*."
  type        = number
  default     = 600
}

variable "app_repo_url" {
  description = "Public Git repository with the app."
  type        = string
  default     = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer.git"
}

variable "app_repo_ref" {
  description = "Branch or tag to build. Pin a tag in prod."
  type        = string
  default     = "main"
}

variable "app_dir" {
  description = "Folder in the repo with the Dockerfile."
  type        = string
  default     = "chapter-06-docker"
}

variable "app_version" {
  description = "Value of APP_VERSION inside the container."
  type        = string
  default     = "ch08"
}

variable "image_uri" {
  description = "Chapter 09: a full ECR image URI to pull instead of building from Git. Empty = build from Git."
  type        = string
  default     = ""
}

variable "container_port" {
  description = "Port the app listens on inside the container (5000 for Chapter 06, 8000 for Chapter 09)."
  type        = number
  default     = 5000
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. Empty = HTTP only (dev)."
  type        = string
  default     = ""
}

variable "deletion_protection" {
  description = "Block deleting the load balancer by accident. Stage 4 turns it on."
  type        = bool
  default     = false
}

variable "detailed_monitoring" {
  description = "1-minute server metrics. Stage 4 turns it on."
  type        = bool
  default     = false
}

variable "cpu_target_percent" {
  description = "Stage 4: keep average CPU near this by adding/removing servers. null = no autoscaling policy."
  type        = number
  default     = null
}
