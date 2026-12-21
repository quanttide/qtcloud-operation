# AGENTS（qtcloud-operation · src/studio）

面向在运营工作台（studio）内工作的 agent 的指令。上级纪律见领域仓库 [AGENTS.md](../../../../AGENTS.md)。

## 本 scope 是什么

运营工作台的侧边导航栏：反馈、故事、地图三条。反馈展示原话，故事展示从反馈提炼的用户故事，详情按关联回指来源反馈；地图把已建档故事按用户旅程排成二维工作地图，列表用卡片，详情是独立页面，故事是单元格。

## 现状

三条导航与卡片已起，按视觉稿重做界面（顶栏、88px 侧边栏、页头、搜索与业务／产品过滤器、计数、悬浮卡片、分节详情弹窗、电脑端两列、空状态、窄屏紧凑布局）；功能对齐 cli：反馈／故事／地图 CRUD（地图一范围一图，业务与产品必填）、关键词搜索与分类筛选、关联增删、质检规则维护（右上角入口）、平台层 `business`／`product`；写入被质检拦截时列出违规规则与理由；读公开，写需在右上角粘贴 qtcloud-auth 访问令牌。标准库 `quanttide_operation` 0.1.3。线上 `studio.operation.cloud.quanttide.com`，`studio/*` tag 经 `.github/workflows/deploy-studio.yml` 发布。
