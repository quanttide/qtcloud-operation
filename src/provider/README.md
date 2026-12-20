# qtcloud-operation-provider

量潮产品运营服务端。

## 现状

Feedback CRUD（`GET/POST /feedbacks`、`GET/PUT/DELETE /feedbacks/{id}`）已接入 quanttide-core 模板与 quanttide-auth 账号系统：读公开，写需登录用户，改删只限提交者本人。反馈实体复用产品运营标准库 [`quanttide_operation.Feedback`](../../../../packages/quanttide-operation-toolkit/packages/go/pkg)：内容键 `id`、`content`，审计键 `created_by`、`updated_by`、`created_at`、`updated_at`；provider 内不再另存模型。存量记录用 `cmd/backfill` 补审计键。
