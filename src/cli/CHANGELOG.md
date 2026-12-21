# CHANGELOG — cli

每次 `cli/*` tag 对应一次发布。

## [Unreleased]

## [0.1.1] - 2026-12-21

正式版。命令与 `0.1.1-rc.3` 一致，只把版本号收口。

## [0.1.1-rc.3] - 2026-12-21

### 变更

- 命令与 `0.1.1-rc.2` 一致，只把版本号推进到与 provider 同步

## [0.1.1-rc.2] - 2026-12-21

### 变更

- 命令与 `0.1.1-rc.1` 一致，只把版本号推进到与 provider 同步

## [0.1.1-rc.1] - 2026-12-21

### 变更

- `rule` 的 `target` 增加 `map`，与 provider 地图质检对齐；命令行为不变，只更新帮助文案与文档

## [0.1.1-beta.2] - 2026-12-21

### 变更

- `map create`、`map update` 前置校验范围：`business` 与 `product` 必填（`--business`、`--product` 或在 JSON 里带上），缺失就地报错，不再空跑一趟 provider；与 provider 「一范围一图」对齐，重复范围由 provider 回 `409 duplicate_map`。

## [0.1.1-beta.1] - 2026-12-21

首个 beta。在 0.1.1-alpha.1 的基础上增加用户故事地图子命令。

### 新增

- `map` 子命令：`list` / `get` / `create --json` / `update --json` / `delete`，对齐 provider `/maps` 用户故事地图；`create`／`update` 可带 `--business`、`--product`；标准库 `quanttide-operation` 升到 0.1.3（新增 `StoryMap`）。

## [0.1.1-alpha.1] - 2026-12-21

首个 alpha。在 0.1.0 基础上增加质检规则子命令，对齐 provider `/rules`。

### 新增

- `rule` 子命令：`list`（可选 `--target`）/ `get` / `create` / `update` / `delete`，对齐 provider `/rules` 质检规则接口；字段 `target`、`key`、`title`、`question`、`severity`，`update` 整条替换可编辑字段。
- `rule list --target` 接 provider `/rules?target=` 过滤；API 网关已补 `target` 查询参数映射。

## [0.1.0] - 2026-12-21

首个正式版。命令与 `0.1.0-rc.3` 一致，只把版本号收口。

### 范围

- `feedback`：`list` / `get` / `create --content` / `update` / `delete`
- `story`：`list` / `get` / `create --json` / `update --json` / `delete`
- `relation`：`list` / `get` / `create --feedback --story` / `delete`（没有 `update`：改哪一头都等于断一条连一条）
- 默认直连生产网关 `https://api.quanttide.com/qtcloud-operation`，缺省复用 `qtcloud-auth` 登录态；`feedback`／`story` 的 `create`／`update` 另有可选 `--business`、`--product`。
- 安装：`cargo install --path src/cli --locked`。

## [0.1.0-rc.3] - 2026-12-21

### 变更

- 版本号推进到 `0.1.0-rc.3`，用于验证 `actions/checkout` 升到 v5（Node 24）后的流水线运行；命令与 `0.1.0-rc.2` 完全一致。

## [0.1.0-rc.2] - 2026-12-21

### 变更

- 版本号推进到 `0.1.0-rc.2`，用于验证新增的 `release-cli` 流水线（`cli/*` tag 自动跑测试、核对版本并建 Release）；命令与 `0.1.0-rc.1` 完全一致。

## [0.1.0-rc.1] - 2026-12-21

候选发布：与 0.1.0-beta.7 功能一致（`feedback`、`story`、`relation` 三套子命令），只把版本号对齐候选发布。

## [0.1.0-beta.7] - 2026-12-21

### 新增

- `relation` 子命令：`list`／`get`／`create`（`--feedback`、`--story`）／`delete`，对齐标准库 `quanttide_operation::FeedbackToStory`；没有 `update`，改哪一头都等于断一条连一条。

### 变更

- 标准库 `quanttide-operation` 升到 0.1.2（新增反馈—用户故事关联模型）。

## [0.1.0-beta.6] - 2026-12-20

### 变更

- `feedback list` 增加 `business`、`product` 两列；`story list` 同样补这两列，便于从平台按业务/产品总结。

## [0.1.0-beta.5] - 2026-12-20

### 新增

- `feedback` / `story` 的 `create`、`update` 增加可选 `--business`、`--product`，写入平台层业务/产品标记。

## [0.1.0-beta.4] - 2026-12-20

### 变更

- 写入令牌缺省复用 `qtcloud-auth` 登录态（`~/.config/quanttide/credentials.json`），不再每次手动传 `--token`；显式 `--token` / `QTCLOUD_TOKEN` 仍优先。

## [0.1.0-beta.3] - 2026-12-20

### 新增

- `story` 子命令：`create` / `list` / `get` / `update` / `delete`，`create`、`update` 用 `--json` 直接吃整条故事 JSON，对齐标准库 `quanttide_operation::Story`。

## [0.1.0-beta.2] - 2026-12-20

### 变更

- 全局 `--base-url` 默认值改为生产网关 `https://api.quanttide.com/qtcloud-operation`，上云不再需要手动带地址；本地联调用 `--base-url` 覆盖。
- 删除与 `create` 功能重复的 `upload`（连同 Markdown 解析）：加反馈统一走 `create --content`，一次一段原话。

## [0.1.0-beta.1] - 2026-12-20

### 变更

- 首个 beta 版本：反馈命令（`list` / `get` / `create` / `update` / `delete` / `upload`）、`get` 审计行展示、非 2xx 保留响应体固定下来发布；版本固定为 `0.1.0-beta.1`。

## [0.1.0-alpha.2] - 2026-12-20

### 变更

- 反馈模型改用产品运营标准库 `quanttide-operation` 的 `Feedback`，依赖升到 `0.1.1`：内容键 `id` / `content`，审计键 `created_by` / `updated_by` / `created_at` / `updated_at`；`create` / `update` 只收 `--content`，`upload` 把每个 `### 标题` 及其下正文合成一条原话。
- `feedback get` 详情页展示审计行（建档人、建档时间、更新人、更新时间），空值不占位；`list` 输出保持 `ID` / `content` 两列不变。
- 非 2xx 响应不再丢响应体：错误信息带上 provider 返回的 JSON，不再只报裸状态码。

## [0.1.0-alpha.1] - 2026-12-19

### 新增

- `feedback` 命令：`list` / `get` / `create` / `update` / `delete`，对齐 provider Feedback 模型。
- `feedback upload --file <md>`：从 Markdown 批量上传，`### 标题` 作 title、其下首段作 description、content 留空。
- 全局 `--api-base` / `--token`（`QTCLOUD_TOKEN`）连接 provider。

## 骨架

- 骨架初始化：clap 入口，命令清单待定
