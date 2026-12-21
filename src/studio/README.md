# qtcloud-operation-studio

运营工作台：反馈、故事两个基本单元。

## 现状

功能对齐 cli：

- 反馈：列表、详情、新建、局部编辑、删除（含可选 `business`／`product`），支持关键词搜索与业务／产品分类筛选；
- 故事：列表、详情、新建、编辑、删除（三段式与验收条件表单），支持关键词搜索与业务／产品分类筛选；
- 关联：在故事详情里查看、建立、断开与反馈的关联；
- 质检规则：右上角「质检规则」查看、按对象层过滤、新建、编辑、删除 provider `/rules`；
- 界面：顶栏品牌标、88px 侧边栏（反馈／故事）、页头带主按钮、搜索框与业务／产品过滤器、计数、悬浮卡片、分节详情弹窗（验收标准带序号，来源反馈卡片可查看详情与断开），电脑端两列、窄屏自动收紧；
- 写入被质检拦截时弹窗列出违规规则与理由，质检不可用、规则键重复均有提示；
- 读公开免登录；写操作在右上角粘贴 qtcloud-auth 访问令牌后进行，令牌存浏览器 localStorage。

标准库 `quanttide_operation` 0.1.2。线上地址 `https://studio.operation.cloud.quanttide.com`，由 `studio/*` tag 经 `.github/workflows/deploy-studio.yml` 发布。
