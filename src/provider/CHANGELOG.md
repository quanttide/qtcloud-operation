# CHANGELOG — provider

每次 `provider/*` tag 对应一次发布。

## [Unreleased]

### 变更

- 反馈模型改用产品运营标准库 `quanttide_operation.Feedback`（`id`、`content`），删除 provider 内的旧模型（`title` / `description` / `created_at` / `updated_at` / `created_by` / `updated_by`）与审计写回；`content` 为唯一必填字段。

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
