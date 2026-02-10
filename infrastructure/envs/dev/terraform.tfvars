aws_region   = "us-east-1"
env          = "dev"
project_name = "mlops"

aws_account_id = "123456789012"

vpc_cidr = "172.20.0.0/16"

http_access = ["0.0.0.0/0"]

ingress_rules = [
  {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    self        = false
  },
  {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    self        = false
  },
  {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    self        = false
  }
]

cluster_version = "1.33"

min_size     = 1
desired_size = 1
max_size     = 2

capacity_type  = "SPOT"
instance_types = ["t3.medium"]
disk_size      = 50

gitlab_repos = [
  "https://gitlab.com/your-org/crypto-mlops"
]

namespace_service_accounts = [
  {
    namespace       = "mlops-system"
    service_account = "mlflow"
  }
]

s3_api_bucket = "crypto-mlops-dev-artifacts"