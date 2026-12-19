# lite 发布分发桶（IaC）
#
# 桶 qtcloud-operation-lite：Vite 静态站（src/lite 构建 dist/）。
# 部署流水线：.github/workflows/deploy-lite.yml（lite/* tag → npm build → ossutil cp）。

resource "alicloud_oss_bucket" "lite" {
  bucket = "qtcloud-operation-lite"

  website {
    index_document = "index.html"
    error_document = "404.html"
  }
}

# 2023 后新桶默认「阻止公共访问」，会让 public-read 失效
resource "alicloud_oss_bucket_public_access_block" "lite" {
  bucket              = alicloud_oss_bucket.lite.bucket
  block_public_access = false
}

resource "alicloud_oss_bucket_acl" "lite" {
  bucket = alicloud_oss_bucket.lite.bucket
  acl    = "public-read"

  # 必须在关闭「阻止公共访问」之后再设公共读，否则首次创建桶时报 403
  depends_on = [alicloud_oss_bucket_public_access_block.lite]
}
