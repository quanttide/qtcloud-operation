# qtcloud-operation-cli

量潮产品运营命令行工具。

## 现状

`feedback` 子命令已起：`create` / `list` / `get` / `update` / `delete`，反馈模型复用标准库 `quanttide-operation` v0.1.1：内容键 `id`、`content`，审计键 `created_by`、`updated_by`、`created_at`、`updated_at`（`get` 详情展示审计行）；全局 `--base-url` 默认直达生产网关 `https://api.quanttide.com/qtcloud-operation`、`--token`（`QTCLOUD_TOKEN`）。
