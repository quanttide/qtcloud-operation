# =============================================================================
# studio 发布分发桶 + CDN + DNS（studio.operation.cloud.quanttide.com）
#
# 链路：OSS 静态网站桶（qtcloud-operation-studio，公共读）→ CDN 加速（源站 443）
#       → CNAME 接入（云解析）→ 用户浏览器
#
# 部署流水线：.github/workflows/deploy-studio.yml
#   （studio/* tag → flutter build web → ossutil cp → 刷新 CDN）。
#
# 说明（对齐本仓 lite.tf / cdn.tf 的成熟实践）：
#   - 桶 ACL 公共读；公共读桶不开启 l2_oss_key 私有回源
#   - 强制 HTTPS：https_force 开
#   - 证书：acme.sh 签发单域名证书（*.cloud.quanttide.com 泛证书不覆盖三级子域），
#     经 SetCdnDomainSSLCertificate 绑定，reloadcmd 见
#     ~/.acme.sh/deploy-cdn-cert-studio_operation_cloud.sh；terraform 不管证书内容
#   - 前置：quanttide.com 已完成 ICP 备案
# =============================================================================

resource "alicloud_oss_bucket" "studio" {
  bucket = "qtcloud-operation-studio"

  # 静态网站托管：Flutter Web 入口 index.html
  website {
    index_document = "index.html"
    error_document = "404.html"
  }
}

# 2023 后新桶默认「阻止公共访问」，会让 public-read 失效
resource "alicloud_oss_bucket_public_access_block" "studio" {
  bucket              = alicloud_oss_bucket.studio.bucket
  block_public_access = false
}

resource "alicloud_oss_bucket_acl" "studio" {
  bucket = alicloud_oss_bucket.studio.bucket
  acl    = "public-read"

  # 必须在关闭「阻止公共访问」之后再设公共读，否则首次创建桶时报 403
  depends_on = [alicloud_oss_bucket_public_access_block.studio]
}

resource "alicloud_cdn_domain_new" "studio" {
  domain_name = "studio.operation.cloud.quanttide.com"
  cdn_type    = "web"

  # 源站：OSS 静态网站桶，与 deploy-studio.yml 的 OSS_BUCKET 必须一致
  sources {
    content  = "qtcloud-operation-studio.oss-cn-hangzhou.aliyuncs.com"
    type     = "oss"
    port     = 443
    priority = 20
  }
}

# 强制 HTTPS：HTTP 请求 301 跳转 HTTPS
resource "alicloud_cdn_domain_config" "studio_https_force" {
  domain_name   = alicloud_cdn_domain_new.studio.domain_name
  function_name = "https_force"
  function_args {
    arg_name  = "enable"
    arg_value = "on"
  }
}

# ── DNS：CNAME 接入（rr 是相对 quanttide.com 的独立值） ────────────────────

resource "alicloud_alidns_record" "studio" {
  domain_name = "quanttide.com"
  rr          = "studio.operation.cloud"
  type        = "CNAME"
  value       = alicloud_cdn_domain_new.studio.cname
  ttl         = 600
}
