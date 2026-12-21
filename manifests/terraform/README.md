# Terraform 清单

部署资源（容器、静态站、CDN、域名）的 Terraform 配置落在这里。

- `fc.tf`：provider 的 FC 容器、HTTP 触发器与数据桶；
- `lite.tf`、`cdn.tf`：lite 发布桶与 CDN／DNS（`lite.operation.cloud.quanttide.com`）；
- `studio.tf`：studio 发布桶与 CDN／DNS（`studio.operation.cloud.quanttide.com`）。

各 scope 用自己的 state 键并只 `-target` 自己的资源，见 `.github/workflows/deploy-*.yml`。
