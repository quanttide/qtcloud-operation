# AGENTS（qtcloud-operation）

量潮产品运营云应用仓库的 agent 工作约定。领域纪律见 [域仓库 AGENTS.md](../../AGENTS.md)，本文件只写这个应用的事。

## 这个应用是什么

运营云：把内容、活动、用户装进一个工作台，并把做好的物料交出去。lite 面向内部用户交付物料，studio 是反馈／故事两条导航栏的工作台。

## 六个 scope

| scope | 形态 | 现状 |
| :--- | :--- | :--- |
| `src/cli` | Rust clap 骨架 | 骨架已起，命令清单待定 |
| `src/lite` | Vite + React + TypeScript | 骨架已起，页面待定 |
| `src/site` | Vite + React + TypeScript | 骨架已起，页面待定 |
| `src/provider` | Go 单二进制 | 骨架已起，端点待定 |
| `src/studio` | Flutter（Web／桌面包） | 两条导航与卡片已起，读写对齐 cli，已上线 |
| `docs` | MyST 文档站 | 已起站 |

## 纪律

- 各 scope 独立发版（`cli/`、`lite/`、`site/`、`provider/`、`studio/`、`docs/` 各自 tag），没有统一出口；
- 内容、活动、用户的事实源在领域仓的档案与语境，应用不另存一份；
- 动手前先看对应 scope 的 `AGENTS.md` 与 `ROADMAP.md`，scope 内的事不越到别的 scope。

## 提交与推送

提交后直接推送；目录级改动自成一条提交，随领域仓指针一并推进。
