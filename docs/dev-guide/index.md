# 开发者指南

本仓库五个 scope 与 docs 各自独立发版，没有统一出口：

| scope | 语言／形态 | 部署 |
| :--- | :--- | :--- |
| `src/cli` | Rust clap 骨架 | crates.io |
| `src/lite` | Vite + React + TypeScript | 静态站 + CDN |
| `src/site` | Vite + React + TypeScript | 静态站 + CDN |
| `src/provider` | Go 单二进制 | 容器 |
| `src/studio` | Flutter（Web／桌面） | 静态站（`studio.operation.cloud.quanttide.com`，`studio/*` tag） |
| `docs` | MyST 文档站 | 静态站 |

各 scope 部署状态见 [STATUS.md](../../STATUS.md)。

## studio 页面级文档

- [地图详情页 UI 描述](studio/map-ui.md) —— 页面结构、二维布局、视觉与交互口径
- [地图详情页开发指南](studio/map-implementation.md) —— 数据契约、渲染流程、写入与测试
