# ROADMAP — qtcloud-operation

运营云的工程待办，一格一条；状态快照见 [STATUS.md](STATUS.md)。运营框架与阶段规划归领域仓的 `data/roadmap` 与 `data/profile`，本文件只管本仓的工程。

## 待办

- 定内容、活动、用户三类的字段：内容按来源分四类（求助帖、过程记录、学员作品、选题信号）、用户按参与深度分层（外圈读者、回应者、学员、共建者），字段没定死之前不写服务端
- 定 lite 与 studio 的物料交接方式：studio 里的内容与活动如何变成 lite 可交付的物料
- lite 先起物料列表与详情两页，用真实物料喂，不铺全量功能
- studio 先起内容／活动／用户三条导航与卡片骨架
- provider 端点随字段收敛再定，不超前设计
- lite 与 cli 跟进反馈模型变更：provider 已改用 `id`／`content`（无标题、摘要、创建人），两端的卡片、`created_by` 过滤需改到 `content` 上
- cli 的命令从仓里反复手动执行的步骤里长出来，先不预设清单
