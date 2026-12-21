# qtcloud-operation-provider

量潮产品运营服务端。

## 现状

反馈、用户故事与两者的关联已接入 quanttide-core 模板与 quanttide-auth 账号系统：读公开，写需登录用户，改删只限提交者本人。

- `/feedbacks`（`GET/POST`、`GET/PUT/DELETE /{id}`）：实体复用产品运营标准库 [`quanttide_operation.Feedback`](../../../../packages/quanttide-operation-toolkit/packages/go/pkg)，内容键 `id`、`content`，审计键 `created_by`、`updated_by`、`created_at`、`updated_at`。
- `/stories`（同形 CRUD）：复用 `quanttide_operation.Story`（`name`、`label`、`story`、`criteria`），建改走 `Validate`。
- `/relations`（`GET/POST`、`GET/DELETE /{id}`）：复用 `quanttide_operation.FeedbackToStory`，只收两端引用与审计四键；建时校验两头已建档、同一对只连一次（重复 `409 duplicate_relation`）；没有 PUT——改哪一头都等于断一条连一条，断了不删两头。
- `/maps`（`GET/POST`、`GET/PUT/DELETE /{id}`）：用户故事地图，复用 `quanttide_operation.StoryMap`（`id`、`journeys[{id,label,parent}]`、`placements[{story_id,journey_id}]`），另带 `business`／`product`；读公开，写需登录，改删限建档人；地图 id 由服务端生成 UUID，落点故事须已建档，数组顺序落库保留。一范围一图：`business` 与 `product` 必填，同一业务、同一产品只允许一张图，重复范围返回 `409 duplicate_map`。
- `/rules`（`GET/POST`、`GET/PUT/DELETE /{id}`）：质检规则，字段 `target`（`feedback`／`story`／`relation`／`map`）、`key`、`title`、`question`、`severity`，存于 `rules` 集合（随现有存储驱动落 OSS）；列表支持 `?target=feedback|story|relation|map` 过滤；读公开，写需登录，改删不按建档人限制，重复 `key` 返回 `409 duplicate_rule`。
- 反馈、故事、关联、地图的新建与更新在写入前按 target 读取当前规则调 DeepSeek 质检：不合格 `422 quality_rejected`（响应附 `violations`），质检或规则读取失败 `503 quality_unavailable`；未配置 `DEEPSEEK_API_KEY` 时质检关闭。地图质检只送旅程位置路径与落点故事名，不送故事正文。
- 反馈与故事记录另带可选 `business`、`product`（平台层元数据，不进标准库）；关联不抄这两项，标记只留在一端。

存量记录用 `cmd/backfill` 补审计键。存量记录的 id 已在 2026-12-21 从 core 早期的 32 位 hex 迁成 UUID；关联与地图落点同步改写，迁移前的快照留在桶内 `_backup/2026-12-21-ids/`。
