# qtcloud-operation-studio

运营工作台：反馈、故事两个基本单元。

## 现状

功能对齐 cli：

- 反馈：列表、详情、新建、局部编辑、删除（含可选 `business`／`product`）；
- 故事：列表、详情、新建、编辑、删除（三段式与验收条件表单）；
- 关联：在故事详情里查看、建立、断开与反馈的关联；
- 读公开免登录；写操作在右上角粘贴 qtcloud-auth 访问令牌后进行，令牌存浏览器 localStorage。

标准库 `quanttide_operation` 0.1.2。线上地址 `https://studio.operation.cloud.quanttide.com`，由 `studio/*` tag 经 `.github/workflows/deploy-studio.yml` 发布。
