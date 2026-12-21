# 运营工作台模块划分

侧边导航栏两个基本单元（反馈、故事），每条一组卡片。模块按约定分四块：

| 目录 | 职责 |
| :--- | :--- |
| `lib/screens/` | 反馈、故事各自的页面与卡片 |
| `lib/widgets/` | 复用组件（登录、表单、确认、摘要、错误提示与重试） |
| `lib/models/` | 平台记录包装：标准库模型加平台层 `business`／`product` |
| `lib/services/` | provider 客户端（读写）、身份云校验与令牌存储 |

Flutter Web 构建与线上部署：`web/`（含自托管回退字体）、`manifests/terraform/studio.tf`、`.github/workflows/deploy-studio.yml`。
