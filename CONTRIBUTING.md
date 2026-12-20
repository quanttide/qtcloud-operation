# 维护指南 — qtcloud-operation

面向在本仓改代码、发版本的人（含 AI）。项目定位见 [README.md](README.md)，各 scope 路线见 `src/*/ROADMAP.md`。

## 目录

| 路径 | 内容 |
| :--- | :--- |
| `src/cli/` | 运营命令行工具（Rust） |
| `src/lite/` | 运营轻端：为内部用户交付物料 |
| `src/site/` | 运营门面站 |
| `src/provider/` | 运营云服务端（Go） |
| `src/studio/` | 运营工作台（Flutter） |
| `docs/` | 文档站（MyST） |
| `manifests/` | 部署资源清单 |
| `scripts/` | 仓内脚本 |
| `tests/` | 集成验证 |

## 测试

改动落在哪个 scope 就跑到哪个 scope：

- `cd src/lite && npm run lint && npm run build`
- `cd src/site && npm run lint && npm run build`
- `cd src/provider && go build ./...`
- `cd src/cli && cargo build`
- `cd src/studio && flutter analyze`

## 版本与发布

- 标签格式 `<scope>/vX.Y.Z`，scope 取 `cli`、`lite`、`site`、`provider`、`studio`、`docs`；
- 每个 tag 必须挂对应 GitHub Release，标题就是 tag 名，正文取该 scope 的 CHANGELOG 段；
- `alpha` / `beta` / `rc` 版本标 **Pre-release**，不占 Latest；
- 根 [CHANGELOG.md](CHANGELOG.md) 只记仓库级大变更，各 scope 细节记各自的 CHANGELOG。
