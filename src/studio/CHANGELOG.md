# CHANGELOG — studio

每次 `studio/*` tag 对应一次发布。

## [Unreleased]

## [0.1.0-beta.1] - 2026-12-21

- 侧边导航改为反馈、故事两个基本单元
- 功能对齐 cli：反馈／故事列表、详情、新建、更新、删除（含可选 `business`／`product`），关联的查看、建立、断开
- 登录：右上角粘贴 qtcloud-auth 访问令牌并校验 `/userinfo`，令牌存浏览器 localStorage；写请求带 `Authorization: Bearer`
- provider 客户端支持读写；平台记录包装保留可选 `business`／`product`
- 补 Flutter Web 平台（`web/`，自托管中文回退字体）；`manifests/terraform/studio.tf` 与 `.github/workflows/deploy-studio.yml` 上线 `studio.operation.cloud.quanttide.com`
- 标准库 `quanttide_operation` 0.1.2（审计四键与反馈—用户故事关联模型）；测试覆盖读、写、关联、鉴权与未登录提示
