# API 参考

服务端端点清单，基址 `https://api.quanttide.com/qtcloud-operation`。

- `/feedbacks`：`GET` 列表、`GET /{id}` 详情公开；`POST`、`PUT /{id}`、`DELETE /{id}` 写需登录，改删限提交者本人。
- `/stories`：同形 CRUD；写需登录，改删限提交者本人。
- `/relations`：`GET` 列表、`GET /{id}` 公开；`POST`、`DELETE /{id}` 写需登录，删限建立者本人；无 `PUT`，断了不删两头。

字段与语义见 [provider/README.md](../../src/provider/README.md)。
