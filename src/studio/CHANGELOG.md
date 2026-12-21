# CHANGELOG — studio

每次 `studio/*` tag 对应一次发布。

## [Unreleased]

- 骨架初始化：NavigationRail 两条导航（反馈、故事）与冒烟测试
- 引入产品运营标准库 `quanttide_operation` 0.1.2（审计四键与反馈—用户故事关联模型）
- 侧边导航由内容／活动／用户改为反馈、故事两个基本单元
- 新增只读 provider 客户端（`GET /feedbacks`、`/stories`、`/relations`）与平台记录包装（保留可选 `business`／`product`）
- 反馈卡片展示原话摘要与全文、审计行；故事卡片展示故事名与能力摘要，详情列三段、验收与由 `FeedbackToStory` 关联的来源反馈
