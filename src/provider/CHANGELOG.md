# CHANGELOG — provider

每次 `provider/*` tag 对应一次发布。

## [Unreleased]

## [0.1.1] - 2026-12-21

正式版。接口与数据与 `0.1.1-rc.3` 一致，只把版本号收口；存量记录的 id 已从 core 早期的 32 位 hex 迁成 UUID（29 条反馈、27 条故事、30 条关联、7 条规则，关联与地图落点同步改写，迁移前快照留在桶内 `_backup/2026-12-21-ids/`）。

依赖仍钉在 core `packages/go v0.1.0-alpha.6`：core 尚未定正式版本，UUID id 生成就在这个 alpha 里。

## [0.1.1-rc.3] - 2026-12-21

### 修复

- 默认规则播种用 `target/key` 派生的固定 UUID v5 作记录 id：多个实例同时启动播种落到同一条记录，不再插出重复规则键；补 `TestRuleStorageSeedDefaultsIsConcurrentSafe` 回归

## [0.1.1-rc.2] - 2026-12-21

### 变更

- 接口与数据与 `0.1.1-rc.1` 一致。只修规则播种测试对列表顺序的依赖：规则 id 改 UUID 后，列表按 id 排序，不再按播种顺序

## [0.1.1-rc.1] - 2026-12-21

### 变更

- 记录 id 改 UUID：core 升到 `packages/go v0.1.0-alpha.6`，`storage.NewID` 生成 UUID v4，反馈、故事、关联、规则的新建 id 与地图 id 一样是 UUID；存量 32 位 hex 记录不改写
- 用户故事地图写入接质检：新增 `map` target 与两条默认规则（`map.journey-axis`、`map.label-shape`），建图与改图前调 DeepSeek，不合格 `422 quality_rejected`、质检不可用 `503 quality_unavailable`；地图质检只送旅程位置路径与落点故事名，不送故事正文
- 规则播种改为按 target 补空：某个 target 一条规则都没有时播种它的默认规则，已有规则不覆盖；新增 target 上线时能补进存量集合

## [0.1.1-beta.2] - 2026-12-21

### 变更

- 用户故事地图按规格「一范围一图」收口：`business` 与 `product` 改为必填（缺失或只有空白返回 `400 invalid_request`，写入前 trim），同一业务、同一产品只允许一张地图；重复建图或把图改到别人占用的范围返回 `409 duplicate_map`，文案带占用图 id。其余接口与数据与 `0.1.1-beta.1` 一致。

## [0.1.1-beta.1] - 2026-12-21

### 新增

- 用户故事地图：新增 `/maps` 与 `/maps/{id}` CRUD（读公开、写需登录、改删限建档人），复用 toolkit `StoryMap`（`id`、`journeys`、`placements` 与审计四键），另带平台层 `business`／`product`；新建与更新走 `StoryMap.Validate` 并核对落点故事已建档，数组顺序原样落库；地图 id 生成 UUID，落点 `story_id` 兼容平台 32 位 hex 故事 ID；toolkit 升到 `packages/go v0.1.3`。

## [0.1.1-alpha.2] - 2026-12-21

### 修复

- 线上 API 网关 `/qtcloud-operation/rules` 列表补 `target` 查询参数声明与映射，`GET /rules?target=feedback|story|relation` 的过滤不再被网关丢弃，非法 target 恢复 `400 invalid_request`；provider 接口与数据与 `0.1.1-alpha.1` 一致。

## [0.1.1-alpha.1] - 2026-12-21

### 新增

- provider 内部增加 `FeedbackRule` / `StoryRule` / `RelationRule` 显式质检规则，规则以 `rules` 集合存进现有持久层（生产为 OSS），启动时集合为空则写入默认规则；新增 `/rules` 编辑接口（`GET/POST /rules`、`GET/PUT/DELETE /rules/{id}`，读公开、写需登录、改删不按建档人限制，重复 key 返回 `409 duplicate_rule`）。反馈、用户故事、关联在新建与更新时按 target 读取当前规则调 DeepSeek 判定，不合格拒绝写入（`422 quality_rejected`，响应附 `violations` 规则键与理由），质检或规则读取失败也不接收（`503 quality_unavailable`）；未配置 `DEEPSEEK_API_KEY` 时质检关闭，行为与既有一致。

## [0.1.0] - 2026-12-21

首个正式版。接口与数据与 `0.1.0-rc.2` 一致，只把版本号收口。

### 范围

- 三条路径：`/feedbacks`、`/stories`、`/relations`。读公开；写需登录用户；改、删限提交者本人；关联额外要求两头已建档、同一对只连一次（重复 `409 duplicate_relation`），断关联不删两头。
- 实体复用产品运营标准库（`quanttide-operation-toolkit/packages/go` v0.1.2）的 `Feedback`、`Story`、`FeedbackToStory`，provider 不另立模型。
- 存量数据：24 条反馈、23 条用户故事、24 条关联，均带审计四键。
- 对外经 API 网关 `https://api.quanttide.com/qtcloud-operation`；数据落阿里云 OSS 私有桶，跑在 FC 容器上。

### 已知偏差

- 平台记录 ID 是 32 位 hex（core 仓储生成），不是规格里的 UUID；按 UUID 格式校验的下游会踩坑。
- `business` / `product` 是平台层自由字段，未进规格，划分范围定下后语义会动。
- `lite` 尚未接关联，`/relations` 目前只有 cli 在用。

## [0.1.0-rc.2] - 2026-12-21

### 变更

- 版本号推进到 `0.1.0-rc.2`，用于验证 CI 动作升级（`setup-go` v7、docker 三件套 v4/v7、`setup-terraform` v4）；接口、数据与 `0.1.0-rc.1` 完全一致。
- 部署流水线新增 GitHub Release 环节：`provider/*` tag 自动按惯例建 Release（标题取 tag 名、正文取本文件对应段、预发布标 Pre-release），与 `cli/*` 对齐。

## [0.1.0-rc.1] - 2026-12-21

候选发布：`/feedbacks`、`/stories`、`/relations` 三条路径的字段与语义冻结。

### 修复

- `PUT /stories/{id}` 不再抹掉建档面。`StoryRecord` 内嵌标准库 `Story`，而 `Story` 里又有一个同名的 `story` 段，原实现 `item.Story = in.Story` 换掉的是整个内嵌结构，连 `id`、`created_by`、`created_at` 一起清空。改为只替换内容面，`created_*` 保留原值；`PUT` 回归测试断言建档面不变。
- 线上 23 条用户故事被上述缺陷清成无主记录（`created_by`、`created_at` 均为空，等于谁都改不了），已用 `cmd/backfill` 恢复：操作人按一次性导入所用的账号补，时间按对象最后修改时间补。

### 变更

- `cmd/backfill` 覆盖 `stories` 集合，新增 `-collections`、`-by`：操作人可考时才写 `created_by`，仍不编造。

### 范围

- 冻结的是 `/feedbacks`、`/stories`、`/relations` 三条路径本身的字段与语义；`business` / `product` 仍是平台自由字段，未进规格，划分范围定下后语义会动。
- 平台记录 ID 是 32 位 hex（core 仓储生成），不是规格里的 UUID。

## [0.1.0-beta.5] - 2026-12-21

### 新增

- 反馈—用户故事关联：`/relations` 与 `/relations/{id}`（读公开；建需登录用户；删限建立者本人）。实体复用标准库 `quanttide_operation.FeedbackToStory`，只存两端引用与审计四键。建时校验两头已建档、同一对只连一次（重复返回 409 `duplicate_relation`）；断了不删两头。没有 PUT：改哪一头都等于断一条连一条，由删除再建立完成。

### 变更

- 标准库升到 `quanttide-operation-toolkit` v0.1.2：新增反馈—用户故事关联模型，模型注释与规格路径对齐 `users/`。

## [0.1.0-beta.4] - 2026-12-20

### 新增

- 平台层业务/产品标记：反馈与用户故事记录各带可选 `business`、`product`（自由字符串，空值不落盘），创建、更新、读取均支持；规格与标准库不变，划分范围由平台后续再定。

## [0.1.0-beta.3] - 2026-12-20

### 新增

- 用户故事 CRUD：`/stories` 与 `/stories/{id}`（读公开；写需登录用户；改、删限提交者本人），实体复用标准库 `quanttide_operation.Story`，请求体即整条故事 JSON，`Validate` 校验三段齐全与验收可判。

## [0.1.0-beta.2] - 2026-12-20

### 变更

- 写入权限从「管理员」放开到「登录用户」：任何持有有效凭据的账号都能写，`/userinfo` 校验凭据、不再要求 `role=admin`；建档人与更新人记 `sub`。
- 改、删只限提交者本人：`created_by` 与 `/userinfo` 的 `sub` 一致才放行，否则 403 `not_author`；反馈是原话，交外人改写就是事实污染。
- 内部仓储包 `internal/store` 改名 `internal/storage`，与 quanttide-core 的持久层同名口径对齐。
- 账号系统关闭（`QTCLOUD_OPERATION_AUTH=off`）时启动打印告警，提醒写入面不鉴权。

## [0.1.0-beta.1] - 2026-12-20

### 变更

- 首个 beta 版本：反馈 CRUD、四个审计属性与存量回填固定下来发布；版本固定为 `0.1.0-beta.1`。
- 验收：pytest 起本地 provider 并用 cli 走完整链路（`apps/qtcloud-operation/tests/`）。

## [0.1.0-alpha.4] - 2026-12-20

### 变更

- 反馈模型改用产品运营标准库 `quanttide_operation.Feedback`，并按标准库 v0.1.1 写明规格：内容键 `id` / `content`，审计键 `created_by` / `updated_by` / `created_at` / `updated_at`。provider 内不再另立模型。
- 写入面补审计：`created_by` / `updated_by` 取 `/userinfo` 的 `sub`，`created_at` / `updated_at` 由服务端生成（ISO 8601，东八区偏移）；局部更新只刷更新面，建档面原值保留。
- 新增 `cmd/backfill` 存量回填：时间取对象最后修改时间，表示人的键留空不伪造，支持 `--dry-run`，可重复执行。

## [0.1.0-alpha.3] - 2026-12-19

### 变更

- 反馈数据改存 OSS（私有桶 `qtcloud-operation-provider`），不再用 FC 实例盘，也不落临时目录；容器回收后数据不丢。
- Dockerfile 基础镜像对齐 Go 1.26，修复镜像构建 `go.mod requires go >= 1.26.4` 失败。

## [0.1.0-alpha.2] - 2026-12-19

### 新增

- Feedback 模型（`id` / `title` / `description` / `content` / `created_at` / `updated_at` / `created_by` / `updated_by`）与 CRUD API：`GET/POST /feedbacks`、`GET/PUT/DELETE /feedbacks/{id}`；读公开，写需管理员。
- 按 provider 模板接入 quanttide-core（`server` / `httpx` / `config` / `repo` / `storage`）与 quanttide-auth（写入面经 `/userinfo` 核对 `role=admin`，审计字段记账号主体）。

## [0.1.0-alpha.1] - 2026-12-14

### 新增

- 首个 `provider/v0.1.0-alpha.1`：基础设施（FC 容器 + HTTP 触发器）与部署流水线落地，健康检查 `GET /healthz`。

- 骨架初始化：`/healthz` 与根路由，端点清单待定
