# AGENTS（qtcloud-operation · src/provider）

面向在服务端内工作的 agent 的指令。上级纪律见领域仓库 [AGENTS.md](../../../../AGENTS.md)。

## 本 scope 是什么

运营云服务端：内容的存取与下发，不含界面。

## 现状

五套接口加账号系统：`/feedbacks`、`/stories`、`/relations`、`/maps`、`/rules`。读公开，写需登录用户，反馈、故事、关联、地图的改删限提交者本人，规则不按建档人限制。反馈、故事、关联、地图的写入前按 target 读取当前质检规则、调 DeepSeek 判定，不合格拒绝写入。

## 范围字段保持自由字符串

`business`／`product` 在反馈、故事、地图上是平台层自由字符串：不进标准库，不进规格。范围划分（内容四类、用户分层、活动三类各怎么存怎么取）还没定，定下之前保持现状——不加枚举、不加校验、不按范围做 `business`／`product` 之外的约束；地图只按「一范围一图」判唯一。

## 记录 ID

记录 id 一律 UUID，由 core 的 `storage.NewID()` 生成。core 早期生成的 32 位 hex 存量已在 2026-12-21 迁成 UUID（关联的 `feedback_id`／`story_id`、地图的 `placements.story_id` 同步改写）；新写入不再产生 hex。
