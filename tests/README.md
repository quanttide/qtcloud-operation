# 集成验证

跨 scope 的端到端测试放这里：pytest 起本地 provider（Go 二进制），再用 cli（Rust 二进制）走 create / get / update / list / delete。示例与契约字段在 `conftest.py` 里本仓库内定义，不跨仓读规格。

在 `apps/qtcloud-operation` 下跑：

```bash
python3 -m pytest
```

依赖 Go 与 Cargo 工具链，缺任一则相关用例跳过；构建产物落在 `tests/build/`（已被忽略）。
