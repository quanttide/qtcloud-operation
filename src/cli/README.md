# qtcloud-operation-cli

量潮产品运营命令行工具。

## 现状

`feedback` 与 `story` 子命令已起：`feedback` 走 `create` / `list` / `get` / `update` / `delete`，`story` 走 `create`（`--json`）/ `list` / `get` / `update`（`--json`）/ `delete`，`relation` 走 `create`（`--feedback`、`--story`）/ `list` / `get` / `delete`，`map` 走 `create`（`--json`，必带 `--business`、`--product`，一范围一图）/ `list` / `get` / `update`（`--json`）/ `delete`，对齐 provider `/maps` 用户故事地图，`rule` 走 `create`（`--target`、`--key`、`--title`、`--question`、可选 `--severity`）/ `list`（可选 `--target`）/ `get` / `update`（整条替换可编辑字段）/ `delete`，对齐 provider `/rules`；模型复用标准库 `quanttide-operation` v0.1.3：反馈内容键 `id`、`content`，用户故事为 `name`、`label`、`story`、`criteria`，关联为 `feedback_id`、`story_id`，地图为 `journeys`、`placements`，审计键 `created_by`、`updated_by`、`created_at`、`updated_at`（`get` 详情展示审计行）；全局 `--base-url` 默认直达生产网关 `https://api.quanttide.com/qtcloud-operation`、`--token`（`QTCLOUD_TOKEN`，缺省复用 `qtcloud-auth` 登录态）；`feedback`／`story` 的 `create`／`update` 另有可选 `--business`、`--product`，写入平台层业务/产品标记。
