# 集成验证

跨 scope 的端到端测试放这里：pytest 起本地 provider（Go 二进制），再用 cli（Rust 二进制）走 create / get / update / list / delete。规格示例与属性列表从 `docs/specification` 现取，不另存副本。

在 `apps/qtcloud-operation` 下跑：

```bash
python3 -m pytest
```

依赖 Go 与 Cargo 工具链，缺任一则相关用例跳过；构建产物落在 `tests/build/`（已被忽略）。
