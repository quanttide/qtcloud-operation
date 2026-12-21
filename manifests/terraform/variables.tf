variable "region" {
  description = "阿里云地域"
  type        = string
  default     = "cn-hangzhou"
}

variable "project" {
  description = "项目名（资源命名前缀）"
  type        = string
  default     = "qtcloud-operation"
}

variable "environment" {
  description = "环境：dev / prod"
  type        = string
  default     = "prod"
}

variable "image" {
  description = "FC 容器镜像（ACR 地址）。由 CI 注入，实例地址属敏感信息不写默认值"
  type        = string
}

variable "fc_memory" {
  description = "函数内存（MB）"
  type        = number
  default     = 512
}

variable "fc_timeout" {
  description = "函数超时（秒）"
  type        = number
  default     = 60
}

variable "oss_endpoint" {
  description = "OSS 地域端点（provider 反馈数据桶）"
  type        = string
  default     = "oss-cn-hangzhou.aliyuncs.com"
}

variable "oss_access_key_id" {
  description = "provider 运行时访问 OSS 的 AccessKey ID（由 CI 从 secrets 注入）"
  type        = string
  sensitive   = true
}

variable "oss_access_key_secret" {
  description = "provider 运行时访问 OSS 的 AccessKey Secret（由 CI 从 secrets 注入）"
  type        = string
  sensitive   = true
}

variable "deepseek_api_key" {
  description = "provider 质检调用 DeepSeek 的 API Key（由 CI 从 secrets 注入；留空则关闭质检）"
  type        = string
  sensitive   = true
  default     = ""
}
