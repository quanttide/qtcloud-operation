# qtcloud-operation 状态报告

> 更新日期：2026-12-21
> 仓库：quanttide/qtcloud-operation

## Scope 状态

| Scope | 最新版本 | 状态 |
| :--- | :--- | :--- |
| CLI (`src/cli`) | 0.1.1 | `feedback`、`story`、`relation`、`map`、`rule` 五个子命令各 list/get/create/update/delete（relation 无 update），模型复用标准库 v0.1.3，`get` 展示审计行，`--business`／`--product` 写平台层标记；`map` 对齐 provider `/maps`（范围必填，一范围一图，缺失就地报错），`rule` 对齐 provider `/rules`（`list` 可按 `--target` 过滤） |
| Lite (`src/lite`) | 0.1.0-alpha.3 | 「反馈」页接 provider，卡片读 `GET /feedbacks`、可写原话 `POST /feedbacks`（质检拦截显示理由）；账号密码登录 qtcloud-auth，未登录可读、写需登录，登录态与 studio 不互通；反馈模型复用标准库 |
| Site (`src/site`) | — | 骨架已起，页面未定 |
| Provider (`src/provider`) | 0.1.1 | 反馈、用户故事、反馈—故事关联、用户故事地图、质检规则五套接口 + 账号系统：读公开，写需登录用户，反馈/故事/关联/地图改删限本人；反馈与故事带可选 business／product，记录 id 一律 UUID（core `v0.1.0-alpha.6`，存量已在 2026-12-21 迁移）；地图范围（business／product）必填且一范围一图（重复 `409 duplicate_map`）；地图复用 toolkit v0.1.3 `StoryMap`；质检规则存 OSS，反馈／故事／关联／地图写入前调 DeepSeek 拦截不合格内容 |
| Studio (`src/studio`) | 0.1.0 | 反馈、故事、地图三条导航，读写对齐 cli（含关联维护、质检规则维护、用户故事地图、令牌登录），支持关键词搜索与业务／产品分类筛选；地图一范围一图、业务与产品必填，详情为独立二维页面（横轴旅程、纵向层级、故事单元格，编辑删除在右上角菜单）；按视觉稿重做界面（顶栏、88px 侧栏、搜索与过滤器、悬浮卡片、分节详情弹窗、电脑端两列、窄屏紧凑布局）；写入被质检拦截时列出违规规则；线上 `studio.operation.cloud.quanttide.com`；标准库 0.1.3 |
| Docs (`docs`) | — | 已起站，内容待补 |

版本号归项目负责人定，本文件只记现状。
