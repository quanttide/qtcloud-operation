# ============================================================
# provider —— 阿里云 FC 3.0 容器部署
#
# 装配口径见 DevOps 案例集《provider 初始化》：函数名 <应用>-<env>、
# 镜像走 ACR、健康检查固定 GET /healthz、HTTP 触发器走匿名。
# 本仓 provider 尚无持久化驱动，因此不建数据桶；接存储时再加 alicloud_oss_bucket。
# ============================================================

# FC 默认角色：函数执行身份
resource "alicloud_ram_role" "fc" {
  role_name = "${local.app_name_prefix}-fc"
  assume_role_policy_document = jsonencode({
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = ["fc.aliyuncs.com"] }
    }]
    Version = "1"
  })
  description = "Function Compute 默认角色（qtcloud-operation provider）"
}

resource "alicloud_fcv3_function" "this" {
  function_name   = local.app_name_prefix
  description     = "qtcloud-operation provider"
  runtime         = "custom-container"
  handler         = "index.handler"
  cpu             = 0.5
  memory_size     = var.fc_memory
  disk_size       = 512
  timeout         = var.fc_timeout
  internet_access = true
  role            = alicloud_ram_role.fc.arn

  custom_container_config {
    image = var.image
    port  = 8080
  }

  # 反馈走核心 storage 的 OSS 驱动（私有桶，长期存储，不随 FC 实例回收丢失）
  environment_variables = {
    QTCLOUD_OPERATION_STORAGE      = "oss"
    QTCLOUD_OSS_BUCKET             = alicloud_oss_bucket.provider_data.bucket
    QTCLOUD_OSS_ENDPOINT           = var.oss_endpoint
    QTCLOUD_OSS_ACCESS_KEY_ID      = var.oss_access_key_id
    QTCLOUD_OSS_ACCESS_KEY_SECRET  = var.oss_access_key_secret
    QTCLOUD_OPERATION_API_BASE_URL = "https://api.quanttide.com"
    DEEPSEEK_API_KEY               = var.deepseek_api_key
  }

  tags = {
    project     = var.project
    environment = var.environment
  }
}

# HTTP 触发器：网关接入前的直连入口
resource "alicloud_fcv3_trigger" "http" {
  function_name = alicloud_fcv3_function.this.function_name
  trigger_name  = "http"
  trigger_type  = "http"
  qualifier     = "LATEST"
  trigger_config = jsonencode({
    authType = "anonymous"
    methods  = ["GET", "POST", "PUT", "DELETE", "HEAD", "OPTIONS"]
  })
}

# 反馈数据桶（私有）：Feedback 长期存储，不随 FC 实例回收丢失
resource "alicloud_oss_bucket" "provider_data" {
  bucket = "qtcloud-operation-provider"
}
