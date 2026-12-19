# CHANGELOG — cli

每次 `cli/*` tag 对应一次发布。

## [0.1.0-alpha.1] - 2026-12-19

### 新增

- `feedback` 命令：`list` / `get` / `create` / `update` / `delete`，对齐 provider Feedback 模型。
- `feedback upload --file <md>`：从 Markdown 批量上传，`### 标题` 作 title、其下首段作 description、content 留空。
- 全局 `--api-base` / `--token`（`QTCLOUD_TOKEN`）连接 provider。

## 骨架

- 骨架初始化：clap 入口，命令清单待定
