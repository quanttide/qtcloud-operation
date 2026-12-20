# 用 CLI 建反馈与用户故事的关联

反馈收原话，用户故事收提炼，两者各自成形。关联单独记一条：某条反馈支撑了哪条故事。CLI 把两个 ID 连起来，不动两边的正文。

## 准备

命令、登录态与安装同[用 CLI 上传反馈](feedback.md)的准备一节。`list`、`get` 公开可读；`create`、`delete` 需要登录。

## 先拿到两个 ID

```bash
qtcloud-operation feedback list
qtcloud-operation story list
```

列表第一列就是 `ID`。关联只认 ID：反馈与故事的 `name` 改名、`content` 改写都不影响已建的关联。

## 建立关联

```bash
qtcloud-operation relation create --feedback <反馈 ID> --story <故事 ID>
```

成功时打印 `已建立关联 <id>`。两条硬约束由服务端把关：

- **两头都必须已建档**：指向不存在的记录会被拒，返回 `400 invalid_request` 并说明缺哪一头——关联只负责连接，不复制原话，也不复制提炼结果；
- **同一对只连一次**：重复连接返回 `409 duplicate_relation`。多对多指的是不同组合可以并存，不是同一对连多次。

## 核对

列表看 `ID`、`feedback`、`story`：

```bash
qtcloud-operation relation list
```

详情看两端与审计行，即建档人、建档时间、更新人、更新时间：

```bash
qtcloud-operation relation get <id>
```

## 断开关联

```bash
qtcloud-operation relation delete <id>
```

**断了不删两头**：反馈的原话、故事的提炼都还在，可回查。

## 为什么没有 update

关联的内容就是两端引用，改哪一头都等于断一条连一条。要换组合，先 `delete` 再 `create`，不提供会改写已建关联的接口。

## 权限

建关联是全用户都能建；断只认建立者本人，`created_by` 与当前令牌的账号主体不一致就返回 `403 not_author`。

## 常见问题

- 报 `400 invalid_request`：`feedback_id` / `story_id` 缺失，或指向的记录不存在；
- 报 `409 duplicate_relation`：这一对已经连过，`relation list` 里能查到；
- 报 `401 authorization_required`：没登录或登录态失效，重新 `qtcloud-auth login`；
- 报 `403 not_author`：这条关联不是你建的，换建立者账号来断。
