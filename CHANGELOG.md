# Changelog

> 组件版本记录在各 scope 的 CHANGELOG：`src/cli/CHANGELOG.md`、`src/lite/CHANGELOG.md`、`src/site/CHANGELOG.md`、`src/provider/CHANGELOG.md`、`src/studio/CHANGELOG.md`、`docs/CHANGELOG.md`。

## [Unreleased]

### Added

- lite `0.1.0-alpha.4`：顶栏改账号密码登录（接 qtcloud-auth）、新增写一条反馈（原话提交 `POST /feedbacks`，质检拦截显示理由，未登录可读、写需登录）

- studio `0.1.0`：首个正式版（反馈、故事、地图三条导航与 cli 对齐，地图详情按规格重做，程序与 `0.1.0-rc.2` 一致）

- studio `0.1.0-rc.2`：地图详情页按规格重做（240px 旅程列、轻量故事单元格、嵌套层级分组、空地图入口、失效引用可进编辑移除），编辑表单补旅程与落点顺序调整

- studio `0.1.0-rc.1`：晋级发布候选，功能冻结（代码与 `0.1.0-beta.8` 一致）

- provider、cli `0.1.1` 正式版：存量记录 id 已迁 UUID（快照留桶内）

- studio `0.1.0-beta.8`：修正地图详情页全宽与左对齐

- studio `0.1.0-beta.7`：地图详情改为独立页面，横轴旅程、纵向层级，故事为轻量单元格；编辑与删除收进右上角菜单；质检规则补 `map` 对象层

- core `packages/go v0.1.0-alpha.6`：`storage.NewID` 改生成 UUID v4，记录 id 对齐规格；provider 升依赖，反馈／故事／关联／规则的新建 id 改为 UUID，存量 hex 不改写

- provider、cli `0.1.1` 候选：用户故事地图写入接质检（新增 `map` target 与 `map.journey-axis`、`map.label-shape` 两条默认规则，只送旅程路径与落点故事名），规则播种改为按 target 补空；cli 的 `rule --target` 增加 `map`

- studio `0.1.0-beta.6`：对齐 provider「一范围一图」（地图业务与产品必填，重复范围提示 `duplicate_map`）

- provider `0.1.1-beta.2`、cli `0.1.1-beta.2`：用户故事地图按「一范围一图」收口，`business` 与 `product` 必填，同一业务、同一产品只允许一张图（重复 `409 duplicate_map`），cli 侧同步前置校验

- studio `0.1.0-beta.5`：导航新增「地图」，对齐 provider `/maps` 用户故事地图（列表、二维视图、点开故事详情、新建／编辑／删除）；标准库 `quanttide_operation` 升到 0.1.3

- provider `0.1.1-beta.1`、cli `0.1.1-beta.1`：新增用户故事地图，provider 加 `/maps` CRUD（复用 toolkit v0.1.3 `StoryMap`，带 `business`／`product`），cli 加 `map` 子命令；网关补 `/qtcloud-operation/maps` 五条路径

- studio `0.1.0-beta.4`：反馈与故事新增业务、产品分类过滤器（产品选项随业务收窄，与关键词搜索叠加）；电脑端卡片改为两列

- studio `0.1.0-beta.3`：按视觉稿重做 UI 与 UX（顶栏品牌标、88px 侧栏、页头与主按钮、搜索与计数、悬浮卡片、分节详情弹窗、空状态、窄屏紧凑布局）；反馈与故事支持关键词搜索；质检规则页同款界面

- studio `0.1.0-beta.2`：对齐 provider `/rules` 质检规则接口，右上角「质检规则」入口支持按对象层过滤与新建、查看、编辑、删除；写入被质检拦截（`422 quality_rejected`）时弹窗列出违规规则与理由，补 `quality_unavailable`、`duplicate_rule` 中文提示

- studio `0.1.0-beta.1`：侧边导航改为反馈、故事两个基本单元
- cli `0.1.1-alpha.1`：新增 `rule` 子命令（`list`／`get`／`create`／`update`／`delete`），对齐 provider `/rules` 质检规则接口，`rule list` 支持 `--target` 过滤

- provider `0.1.1-alpha.1`：质检规则落 OSS 并加 `/rules` 编辑接口，反馈、故事、关联写入前接 DeepSeek 质检拦截

- provider `0.1.1-alpha.2`：API 网关 `/rules` 列表补 `target` 查询参数映射；provider 接口与数据与 `0.1.1-alpha.1` 一致

- studio `0.1.0-beta.1`：侧边导航改为反馈、故事两个基本单元；功能对齐 cli（反馈／故事 CRUD、关联维护、平台层 `business`／`product`、qtcloud-auth 令牌登录）；标准库 `quanttide_operation` 0.1.2；补 Flutter Web、`deploy-studio.yml` 与 `studio.tf`（线上 `studio.operation.cloud.quanttide.com`）

- provider `0.1.0`、cli `0.1.0`：**首个正式版**。`/feedbacks`、`/stories`、`/relations` 三条路径冻结，cli 三套子命令齐；线上数据 24 条反馈、23 条故事、24 条关联

- provider `0.1.0-rc.2`：接口与 rc.1 一致，用于验证 CI 动作升级；`deploy-provider.yml` 补 GitHub Release 环节（`provider/*` tag 自动建 Release，与 `cli/*` 同款）

- cli `0.1.0-rc.3`：命令与 rc.2 一致，用于验证 `actions/checkout` 升到 v5（Node 24）后的流水线运行

- cli `0.1.0-rc.2`：命令与 rc.1 一致，用于验证 `release-cli` 流水线端到端（tag → 测试 → 版本核对 → 自动建 Release）

- `release-cli.yml`：`cli/*` tag 推来后跑 `cargo test --locked`、核对 tag 与 `Cargo.toml`、`CHANGELOG` 三方一致，再建 GitHub Release（标题取 tag 名，正文取 CHANGELOG 段，alpha／beta／rc 标 Pre-release）；此前 cli 发版靠人工装包，没有 CI 背书

- provider `0.1.0-rc.1`、cli `0.1.0-rc.1`：候选发布，`/feedbacks`、`/stories`、`/relations` 三条路径字段与语义冻结；修掉 `PUT /stories/{id}` 抹建档面的缺陷，回填恢复线上 23 条用户故事的 `created_by`／`created_at`；补关联的 403 回归测试与关联用户指南

- provider `0.1.0-beta.5`、cli `0.1.0-beta.7`：反馈—用户故事关联落地。provider 加 `/relations`（读公开、建需登录、删限建立者，建时校验两头已建档与同一对只连一次，没有 PUT），cli 加 `relation` 子命令；网关补 `/qtcloud-operation/relations` 读写四路径

- provider `0.1.0-beta.4`、cli `0.1.0-beta.6`（固定 beta，不升稳定版）：反馈与用户故事 CRUD、审计属性、改删限提交者本人、平台层业务/产品标记与列表展示（provider、cli）、反馈与故事命令、默认直达生产网关并复用 `qtcloud-auth` 登录态（cli）；新增 pytest 端到端测试验证 cli 访问 provider

- provider 0.1.0-alpha.2：Feedback 模型与 CRUD API，按模板接入 quanttide-core 与 quanttide-auth
- lite 0.1.0-alpha.1：「反馈」「我的」两页，接 provider `GET /feedbacks`
- provider：反馈模型改用产品运营标准库 `quanttide_operation.Feedback`（`id`、`content`），移除旧模型（title／description／审计字段）
- lite、cli、studio 分别引入产品运营标准库 v0.1.0（npm／crates 的 `quanttide-operation`、pub 的 `quanttide_operation`）
- cli 0.1.0-alpha.1：`feedback` 命令与 Markdown 批量 `upload`
- 部署：provider 环境变量、`scripts/api-gateway/deploy.sh`、`deploy-lite.yml` 与 lite 发布桶
- 部署：lite CDN 域名 `lite.operation.cloud.quanttide.com`（`cdn.tf`：CDN 源站 443 + 强制 HTTPS + 云解析 CNAME；发版后刷新 CDN 缓存）
- 仓库初始化：六个 scope（docs + src 五个）与各自骨架、文档站、`manifests/`、`scripts/`、`tests/` 落位

### Changed

- 产品运营标准库升到 v0.1.2（Go 的 `quanttide-operation-toolkit/packages/go` v0.1.2、Rust 的 `quanttide-operation` 0.1.2）：包内新增反馈—用户故事关联模型 `FeedbackToStory`，规格路径迁入 `users/`

### Fixed

- API 网关透传 `Authorization` 头：三个写接口声明 HEAD 请求参数并映射到后端同名头，`/qtcloud-operation` 的写链路不再被网关吞掉凭据；`deploy.sh` 对已存在的 API 改为全量 `modify-api`（显式 `--auth-type ANONYMOUS`），修掉网关默认丢头与误改鉴权类型两个坑
