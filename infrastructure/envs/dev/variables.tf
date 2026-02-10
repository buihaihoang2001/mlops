variable "aws_region" {
  description = "AWS Region"
  type        = string
}

variable "env" {
  description = "Deployment Environment"
  type        = string
}

variable "project_name" {
  description = "Project Name"
  type        = string
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "http_access" {
  description = "List of CIDRs allowed HTTP/HTTPS access"
  type        = list(string)
}

variable "ingress_rules" {
  description = "Ingress rules definition"
  type = list(object({
    description = string
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
    self        = bool
  }))
}

variable "cluster_version" {
  description = "EKS cluster version"
  type        = string
}

variable "min_size" {
  description = "Min node count"
  type        = number
}

variable "max_size" {
  description = "Max node count"
  type        = number
}

variable "desired_size" {
  description = "Desired node count"
  type        = number
}

variable "capacity_type" {
  description = "ON_DEMAND or SPOT"
  type        = string
}

variable "instance_types" {
  description = "EKS node instance types"
  type        = list(string)
}

variable "disk_size" {
  description = "Disk size for nodes"
  type        = number
}

variable "gitlab_repos" {
  description = "GitLab repositories"
  type        = list(string)
}

variable "namespace_service_accounts" {
  description = "Namespace & service account allowed to access secrets"
  type = list(object({
    namespace       = string
    service_account = string
  }))
}

variable "s3_api_bucket" {
  description = "S3 bucket name for API / MLflow artifacts"
  type        = string
}