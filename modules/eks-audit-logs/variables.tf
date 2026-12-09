variable "upwind_organization_id" {
  description = "Upwind organization ID."
  type        = string
}

variable "upwind_integration_client_id" {
  description = "Upwind client ID for the integration (ignored when upwind_credentials_secret_arn is set)."
  type        = string
  default     = null
}

variable "upwind_integration_client_secret" {
  description = "Upwind client secret for the integration (ignored when upwind_credentials_secret_arn is set)."
  type        = string
  default     = null
  sensitive   = true
}

variable "upwind_credentials_secret_arn" {
  description = "ARN of an existing Secrets Manager secret holding the Upwind credentials as JSON: {\"clientId\": ..., \"clientSecret\": ...}. When set, no secret is created."
  type        = string
  default     = null
}

variable "upwind_region" {
  description = "Upwind region to connect to (us, eu, me, ap, au or ca)."
  type        = string
  default     = "us"

  validation {
    condition     = can(regex("^(us|eu|me|ap|au|ca|pdc[0-9]{2})$", var.upwind_region))
    error_message = "upwind_region must be one of: us, eu, me, ap, au, ca."
  }
}

variable "lambda_version" {
  description = "Version of the Upwind log reporter lambda release to deploy. Lambda versions newer than the module default are not supported, because they can need IAM permissions that this module version does not grant."
  type        = string
  default     = "1.2.3" # managed-by-release-automation
}

variable "lambda_runtime" {
  description = "Runtime used by the lambda function."
  type        = string
  default     = "python3.12"
}

variable "cluster_names" {
  description = "EKS cluster names to integrate. Leave empty to integrate every cluster in the region that has audit logging enabled."
  type        = list(string)
  default     = []
}

variable "cloudwatch_subscription_filter_name" {
  description = "Name of the CloudWatch Logs subscription filter created on each cluster log group."
  type        = string
  default     = "upwind-audit-only"
}

variable "filter_pattern" {
  description = "CloudWatch Logs subscription filter pattern."
  type        = string
  default     = "audit.k8s.io"
}

variable "lambda_name" {
  description = "Name of the lambda function. Defaults to UpwindLogReporterLambda-<region>."
  type        = string
  default     = null
}

variable "lambda_handler" {
  description = "Lambda handler entrypoint."
  type        = string
  default     = "lambda_function.handler"
}

variable "lambda_memory_size" {
  description = "Memory (MB) allocated to the lambda."
  type        = number
  default     = 128
}

variable "lambda_reserved_concurrent_executions" {
  description = "Reserved concurrent executions for the lambda. 0 throttles the lambda entirely. null leaves concurrency unreserved."
  type        = number
  default     = null

  validation {
    condition     = var.lambda_reserved_concurrent_executions == null || try(var.lambda_reserved_concurrent_executions >= 0, false)
    error_message = "lambda_reserved_concurrent_executions must be null (unreserved) or >= 0."
  }
}

variable "lambda_timeout" {
  description = "Lambda timeout in seconds."
  type        = number
  default     = 300
}

variable "lambda_log_retention_in_days" {
  description = "Retention (days) for the lambda's own log group."
  type        = number
  default     = 90
}

variable "lambda_log_level" {
  description = "Log level for the lambda."
  type        = string
  default     = "WARNING"

  validation {
    condition     = contains(["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"], var.lambda_log_level)
    error_message = "lambda_log_level must be one of: DEBUG, INFO, WARNING, ERROR, CRITICAL."
  }
}

variable "create_lambda_execution_role" {
  description = "Whether to create the lambda execution IAM role. Set to `false` and pass `lambda_execution_role_arn` to use an existing role."
  type        = bool
  default     = true
  nullable    = false

  validation {
    condition     = var.create_lambda_execution_role || var.lambda_execution_role_arn != null
    error_message = "lambda_execution_role_arn is required when create_lambda_execution_role is false."
  }

  validation {
    condition     = !var.create_lambda_execution_role || var.lambda_execution_role_arn == null
    error_message = "lambda_execution_role_arn requires create_lambda_execution_role = false."
  }

  validation {
    condition = var.create_lambda_execution_role || alltrue([
      for name in [var.lambda_execution_role_name, var.cloudwatch_policy_name, var.secret_policy_name, var.s3_policy_name] : name == null
    ])
    error_message = "lambda_execution_role_name, cloudwatch_policy_name, secret_policy_name and s3_policy_name cannot be set when create_lambda_execution_role is false."
  }
}

variable "lambda_execution_role_arn" {
  description = "ARN of an existing lambda execution IAM role in this account. Requires `create_lambda_execution_role = false`. The role must trust `lambda.amazonaws.com` and allow `logs:CreateLogStream` and `logs:PutLogEvents` on `arn:aws:logs:<region>:<account-id>:log-group:/aws/lambda/<lambda_name>:*`, and `secretsmanager:DescribeSecret`, `secretsmanager:GetSecretValue`, `secretsmanager:PutSecretValue` and `secretsmanager:UpdateSecret` on `arn:aws:secretsmanager:<region>:<account-id>:secret:upwindSecurity/api/credentials-*` (or on `upwind_credentials_secret_arn` followed by `*`), plus `kms:Decrypt` and `kms:GenerateDataKey` if a customer-managed key encrypts the secret. `<lambda_name>` defaults to `UpwindLogReporterLambda-<region>`."
  type        = string
  default     = null

  validation {
    condition     = var.lambda_execution_role_arn == null || can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:role/.+$", var.lambda_execution_role_arn))
    error_message = "lambda_execution_role_arn must be an IAM role ARN, e.g. arn:aws:iam::123456789012:role/UpwindLogReporter."
  }
}

variable "lambda_execution_role_name" {
  description = "Name of the lambda execution IAM role. Defaults to <region>-UpwindReportLogsLambdaExecutionRole."
  type        = string
  default     = null
}

variable "cloudwatch_policy_name" {
  description = "Name of the inline IAM policy granting the lambda access to its own log group. Defaults to <region>-AllowUpwindLambdaAccessCloudWatchPolicy."
  type        = string
  default     = null
}

variable "secret_policy_name" {
  description = "Name of the inline IAM policy granting the lambda access to its credentials secret. Defaults to <region>-AllowUpwindLambdaAccessOwnSecretPolicy."
  type        = string
  default     = null
}

variable "s3_policy_name" {
  description = "Name of the inline IAM policy granting the lambda read access to the Upwind functions bucket. Defaults to <region>-AllowUpwindLambdaAccessS3Policy."
  type        = string
  default     = null
}

variable "secret_recovery_window_in_days" {
  description = "Recovery window (days) when the created credentials secret is deleted. 0 forces immediate deletion."
  type        = number
  default     = 30
}
