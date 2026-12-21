# qtcloud-operation 状态报告

> 更新日期：2026-12-21
> 仓库：quanttide/qtcloud-operation

## Scope 状态

| Scope | 最新版本 | 状态 |
| :--- | :--- | :--- |
| CLI (`src/cli`) | 0.1.0 | `feedback`、`story`、`relation` 三个子命令各 list/get/create/update/delete（relation 无 update），模型复用标准库 v0.1.2，`get` 展示审计行，`--business`／`--product` 写平台层标记 |
| Lite (`src/lite`) | 0.1.0-alpha.3 | 「反馈」页接 provider，反馈模型复用标准库 |
| Site (`src/site`) | — | 骨架已起，页面未定 |
| Provider (`src/provider`) | 0.1.0 | 反馈、用户故事、反馈—故事关联三套 CRUD + 账号系统：读公开，写需登录用户，改删限本人；平台层可选 business／product |
| Studio (`src/studio`) | 0.1.0-beta.1 | 反馈、故事两条导航，读写对齐 cli（含关联维护、令牌登录）；线上 `studio.operation.cloud.quanttide.com`；标准库 0.1.2 |
| Docs (`docs`) | — | 已起站，内容待补 |

版本号归项目负责人定，本文件只记现状。
