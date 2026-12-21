# API 参考

服务端端点清单，基址 `https://api.quanttide.com/qtcloud-operation`。

- `/feedbacks`：`GET` 列表、`GET /{id}` 详情公开；`POST`、`PUT /{id}`、`DELETE /{id}` 写需登录，改删限提交者本人。
- `/stories`：同形 CRUD；写需登录，改删限提交者本人。
- `/relations`：`GET` 列表、`GET /{id}` 公开；`POST`、`DELETE /{id}` 写需登录，删限建立者本人；无 `PUT`，断了不删两头。
- `/maps`：`GET` 列表、`GET /{id}` 公开；`POST`、`PUT /{id}`、`DELETE /{id}` 写需登录，改删限建档人本人；地图含 `journeys` 与 `placements`，落点故事必须已建档，数组顺序即布局顺序；一范围一图，`business` 与 `product` 必填，同一业务、同一产品只允许一张图，重复返回 `409 duplicate_map`。
- `/rules`：`GET` 列表（可带 `?target=feedback|story|relation|map`）、`GET /{id}` 公开；`POST`、`PUT /{id}`、`DELETE /{id}` 写需登录，改删不按建档人限制，重复 `key` 返回 `409 duplicate_rule`。反馈、故事、关联、地图写入前按 target 质检：不合格 `422 quality_rejected`（附 `violations`），质检不可用 `503 quality_unavailable`。

字段与语义见 [provider/README.md](../../src/provider/README.md)。
