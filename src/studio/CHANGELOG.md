# CHANGELOG — studio

每次 `studio/*` tag 对应一次发布。

## [Unreleased]

## [0.1.0-beta.5] - 2026-12-21

- 导航新增「地图」，对齐 provider `/maps` 用户故事地图：列表、二维视图（旅程位置为列、故事按落点顺序自上而下）、点开故事详情；支持新建、编辑、删除地图（旅程位置与故事落点表单、业务／产品标记）
- 标准库 `quanttide_operation` 升到 0.1.3（新增 `StoryMap` 模型）

## [0.1.0-beta.4] - 2026-12-21

- 反馈与故事新增业务、产品分类过滤器：下拉选项取自数据，选中业务后产品选项随之收窄；与关键词搜索叠加生效
- 电脑端卡片改为两列（内容区宽 ≥ 800），窄屏保持单列

## [0.1.0-beta.3] - 2026-12-21

- 按视觉稿重做 UI 与 UX：顶栏品牌标与「质检规则」入口、88px 侧栏（反馈／故事）、页头与主按钮、搜索框与计数、悬浮卡片、大号详情弹窗（分节、验收序号、来源反馈卡片）、空状态与窄屏紧凑布局
- 反馈与故事支持关键词搜索：反馈按原话、ID、业务、产品过滤，故事按标题、谁、做什么、为什么、验收标准过滤
- 质检规则页改用同款页头、卡片与详情交互

## [0.1.0-beta.2] - 2026-12-21

- 对齐 provider `/rules` 质检规则接口：右上角「质检规则」入口列出全部规则，可按对象层（反馈／故事／关联）过滤，支持新建、查看、编辑、删除（读公开，登录即可改删）
- 写入反馈、故事或关联被质检拦截（`422 quality_rejected`）时，弹窗列出违规规则键与中文理由，内容不落库；质检服务不可用（`503 quality_unavailable`）与重复规则键（`409 duplicate_rule`）均有中文提示

## [0.1.0-beta.1] - 2026-12-21

- 侧边导航改为反馈、故事两个基本单元
- 功能对齐 cli：反馈／故事列表、详情、新建、更新、删除（含可选 `business`／`product`），关联的查看、建立、断开
- 登录：右上角粘贴 qtcloud-auth 访问令牌并校验 `/userinfo`，令牌存浏览器 localStorage；写请求带 `Authorization: Bearer`
- provider 客户端支持读写；平台记录包装保留可选 `business`／`product`
- 补 Flutter Web 平台（`web/`，自托管中文回退字体）；`manifests/terraform/studio.tf` 与 `.github/workflows/deploy-studio.yml` 上线 `studio.operation.cloud.quanttide.com`
- 标准库 `quanttide_operation` 0.1.2（审计四键与反馈—用户故事关联模型）；测试覆盖读、写、关联、鉴权与未登录提示
