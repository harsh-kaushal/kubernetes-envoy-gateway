variable "aws_account_id" {
  description = "AWS account for ECR"
  type        = string
}

variable "region" {
  description = "The AWS region in which all resources will be created"
  type        = string
}

variable "app_url" {
  type = string
}

variable "alb_url" {
  type = string
}

variable "namespace" {
  type = string
}

variable "targetNamespace" {
  type = string
}
