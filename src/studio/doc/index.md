# 运营工作台模块划分

导航栏三条（内容、活动、用户），每条一组卡片。模块按约定分四块：

| 目录 | 职责 |
| :--- | :--- |
| `lib/screens/` | 三条导航各自的页面与卡片 |
| `lib/widgets/` | 复用组件 |
| `lib/models/` | 内容、活动、用户的字段模型 |
| `lib/services/` | 对接 provider 的取数 |

字段没定死之前不动 `lib/models`，见 [ROADMAP.md](../ROADMAP.md)。
