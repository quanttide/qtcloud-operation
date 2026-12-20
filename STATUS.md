# qtcloud-operation 状态报告

> 更新日期：2026-12-21
> 仓库：quanttide/qtcloud-operation

## Scope 状态

| Scope | 最新版本 | 状态 |
| :--- | :--- | :--- |
| CLI (`src/cli`) | 0.1.0-beta.6 | `feedback`、`story` 各 list/get/create/update/delete，模型复用标准库 v0.1.2（含审计键），`get` 展示审计行，`--business`／`--product` 写平台层标记 |
| Lite (`src/lite`) | 0.1.0-alpha.3 | 「反馈」页接 provider，反馈模型复用标准库 |
| Site (`src/site`) | — | 骨架已起，页面未定 |
| Provider (`src/provider`) | 0.1.0-beta.4 | 反馈与用户故事 CRUD（id/content + 审计键）+ 账号系统：读公开，写需登录用户，改删限本人；平台层可选 business／product |
| Studio (`src/studio`) | — | 骨架已起，已引入标准库 |
| Docs (`docs`) | — | 已起站，内容待补 |

版本号归项目负责人定，本文件只记现状。
