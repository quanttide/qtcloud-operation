# =============================================================================
# lite CDN + DNS（lite.operation.cloud.quanttide.com）
#
# 链路：OSS 静态网站桶（lite.tf，公共读）→ CDN 加速（源站 443）→ CNAME 接入（云解析）
#       → 用户浏览器
#
# 说明（对齐 qtcloud-crowd manifests/terraform/cdn.tf 的 lite 成熟实践，属族内惯例）：
#   - 桶 ACL 公共读（lite.tf）；公共读桶不开启 l2_oss_key 私有回源
#   - 强制 HTTPS：https_force 开
#   - 其余平台默认功能（oss_auth、ipv6、tls1.3、cc 防护等）由 CDN 建域名时自带
#   - 证书：acme.sh 签发单域名证书（*.cloud.quanttide.com 泛证书不覆盖三级子域），
#     经 SetCdnDomainSSLCertificate 绑定，reloadcmd 见
#     ~/.acme.sh/deploy-cdn-cert-lite_operation_cloud.sh；terraform 不管证书内容（私钥不入库）
#   - 前置：quanttide.com 已完成 ICP 备案
# =============================================================================

resource "alicloud_cdn_domain_new" "lite" {
  domain_name = "lite.operation.cloud.quanttide.com"
  cdn_type    = "web"

  # 源站：OSS 静态网站桶，与 deploy-lite.yml 的 OSS_BUCKET 必须一致（不一致则回源空桶、全站 404）
  sources {
    content  = "qtcloud-operation-lite.oss-cn-hangzhou.aliyuncs.com"
    type     = "oss"
    port     = 443
    priority = 20
  }
}

# 强制 HTTPS：HTTP 请求 301 跳转 HTTPS
resource "alicloud_cdn_domain_config" "lite_https_force" {
  domain_name   = alicloud_cdn_domain_new.lite.domain_name
  function_name = "https_force"
  function_args {
    arg_name  = "enable"
    arg_value = "on"
  }
}

# ── DNS：CNAME 接入（rr 是相对 quanttide.com 的独立值，不随域名串替换） ────────

resource "alicloud_alidns_record" "lite" {
  domain_name = "quanttide.com"
  rr          = "lite.operation.cloud"
  type        = "CNAME"
  value       = alicloud_cdn_domain_new.lite.cname
  ttl         = 600
}
