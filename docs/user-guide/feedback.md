# 用 CLI 上传反馈

写给往运营云灌反馈的内部用户。反馈收的是原话，一字不改，CLI 把一段原话当成一条反馈建档。

## 准备

命令名为 `qtcloud-operation`，默认连生产网关 `https://api.quanttide.com/qtcloud-operation`，上云不必再带地址。机器上还没有时，在仓库内装：

```bash
cargo install --path src/cli --locked
```

写入前先登录一次身份云，CLI 会自动复用登录态：

```bash
qtcloud-auth login
```

也可以用 `--token` 或环境变量 `QTCLOUD_TOKEN` 显式覆盖。`list`、`get` 是公开读，不登录也能看；`create`、`update`、`delete` 需要登录。

## 上传一段话

一条反馈就是一段原话，用 `feedback create --content` 提交：

```bash
qtcloud-operation feedback create --content "在没有这个平台之前，我改动课程比较慢，也不知道要改成什么结构。"
```

成功时打印 `已创建反馈 <id>`。正文一字不改地存下来，所以照说话的原样敲，别顺手改写。多句原话之间用空行分隔，顺序保持原样：

```bash
qtcloud-operation feedback create --content "第一句原话。

第二句原话。"
```

一次提交一条。要传多条，就按条数执行 `create`。

## 核对

列表看 `ID`、`business`、`product` 和正文首个非空行：

```bash
qtcloud-operation feedback list
```

详情看完整原话和审计行，即建档人、建档时间、更新人、更新时间：

```bash
qtcloud-operation feedback get <id>
```

`id` 由服务端生成，`get`、`update`、`delete` 原样传。

## 管理与权限

`update` 只改 `content`，`delete` 删整条：

```bash
qtcloud-operation feedback update <id> --content "改后的原话"
qtcloud-operation feedback delete <id>
```

写是全用户都能写；改和删只认提交者本人，`created_by` 与当前令牌的账号主体不一致就返回 `403 not_author`。

## 常见问题

- 报 `401 authorization_required`：没登录或登录态失效，重新 `qtcloud-auth login`；
- 报 `403 not_author`：这条不是你建的，换本人账号来改删；
- 本地调试连错了环境：默认指向生产网关，连本机服务时带 `--base-url http://localhost:8080`。
