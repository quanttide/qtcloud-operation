# CHANGELOG — lite

每次 `lite/*` tag 对应一次发布。

## [Unreleased]

## [0.1.0-alpha.4] - 2026-12-21

### 新增

- 账号密码登录：接 qtcloud-auth（`quanttide-auth`、`react-quanttide-auth` 0.1.2，`POST /oauth/token`），顶栏「账号 / 密码」登录、退出与账号信息重载；登录态存 localStorage，与 studio 各存一份。未登录可读，写需登录。
- 写一条反馈：原话提交到 `POST /feedbacks`，成功后插到列表最前；被质检拦截时显示 provider 的拒绝理由，令牌失效退回未登录。

### 变更

- 反馈模型改用产品运营标准库 `quanttide-operation` 的 `Feedback`（id、content）；随 provider 去掉 title／description／审计字段，卡片改展示原话摘要，「我的」页与账号过滤移除。

## [0.1.0-alpha.3] - 2026-12-19

### 修复

- 发布流水线补齐 provider 所必需的 OSS 变量（`TF_VAR_oss_access_key_id/secret`），修复 `terraform apply` 因缺变量退出。

## [0.1.0-alpha.2] - 2026-12-19

### 修复

- 发布桶公共读 ACL 在关闭「阻止公共访问」之后执行（`depends_on`），修复首次创建桶时 ACL 403。

## [0.1.0-alpha.1] - 2026-12-19

### 新增

- 「反馈」页：卡片展示 `title` 与 `description`，点开看完整 `content`，数据接运营云 provider `GET /feedbacks`。
- 「我的」页：粘贴 qtcloud-auth 访问令牌，经 `/userinfo` 取当前账号，按 `created_by` 过滤本人反馈。
- 新增 `feedback.ts`（模型、API 基址与 me 判定）；App 改为「反馈 / 我的」双视图。

## 骨架

- 骨架初始化：Vite + React + TypeScript，首页一个
