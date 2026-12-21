# AGENTS（qtcloud-operation · src/lite）

面向在运营云轻端（lite）内工作的 agent 的指令。上级纪律见领域仓库 [AGENTS.md](../../../../AGENTS.md)。

## 本 scope 是什么

运营云轻端：为内部用户交付物料——做好的内容及使用方式、活动方案、用户运营策略等。

## 现状

Vite + React + TypeScript，一页「反馈」：卡片读 `GET /feedbacks`，原话写 `POST /feedbacks`。登录走 qtcloud-auth 账号密码（`react-quanttide-auth`），未登录可读、写需登录；登录态与 studio 不互通，各存各的 localStorage。物料仍待定，数据来自 provider，页面不内置内容。
