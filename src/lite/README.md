# qtcloud-operation-lite

运营云轻端：为内部用户交付物料。

## 现状

- 反馈：卡片展示原话摘要，点开看全文；模型直接复用标准库 `quanttide-operation`（`id`、`content`），数据接 provider `GET /feedbacks`。
- 写一条反馈：原话提交到 `POST /feedbacks`，成功后插到列表最前；被质检拦截时显示 provider 的拒绝理由。
- 登录：账号密码登录 qtcloud-auth（`quanttide-auth` / `react-quanttide-auth`，`POST /oauth/token`），登录态存浏览器 localStorage，与 studio 各存一份。未登录可读，写需登录。
