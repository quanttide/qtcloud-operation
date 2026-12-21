# ROADMAP — qtcloud-operation

运营云的工程待办，一格一条；状态快照见 [STATUS.md](STATUS.md)。运营框架与阶段规划归领域仓的 `data/roadmap` 与 `data/profile`，本文件只管本仓的工程。

## 待办

- 定内容、活动、用户三类的字段：内容按来源分四类（求助帖、过程记录、学员作品、选题信号）、用户按参与深度分层（外圈读者、回应者、学员、共建者），字段没定死之前不写服务端
- 定 lite 与 studio 的物料交接方式：studio 里的反馈与故事如何变成 lite 可交付的物料
- lite 先起物料列表与详情两页，用真实物料喂，不铺全量功能
- 网页端登录态不互通：lite 与 studio 各存一份 token，统一登录另排
- studio 已上线 `studio.operation.cloud.quanttide.com` 并随 `studio/*` tag 发布；筛选、搜索与统一登录按真实使用再补
- provider 端点随字段收敛再定，不超前设计
- cli 的命令从仓里反复手动执行的步骤里长出来，先不预设清单
