# 用 CLI 上传用户故事

用户故事是把一条原始反馈提炼成「谁、要什么、为什么」三段的加工品，结构比反馈复杂，CLI 用 `--json` 直接收整条故事。

## 准备

信号与反馈相同：默认连生产网关，写入要 `QTCLOUD_TOKEN`。取令牌和安装见[用 CLI 上传反馈](feedback.md)的准备一节。

## 故事 JSON 的形状

一条故事就是一份 JSON，键按规格来：

```json
{
  "name": "new-course-diagnosis",
  "label": "新课衔接诊断",
  "story": {
    "who": "课程负责人",
    "what": "在衔接关系未定时诊断新课的衔接断层",
    "why": "不必先想清衔接蓝图就能判断新课该补什么"
  },
  "criteria": [
    {
      "given": "课程云里已有“AI 编程”“生产实习”两门课",
      "then": "报出至少一处衔接断层"
    }
  ]
}
```

`id` 和四个审计键（`created_by`、`updated_by`、`created_at`、`updated_at`）由服务端生成，不用自己填；填了也会被覆盖。

## 上传

把上面整份 JSON 作为 `--json` 的值传进去：

```bash
qtcloud-operation story create --json '{"name":"new-course-diagnosis","label":"新课衔接诊断","story":{"who":"课程负责人","what":"在衔接关系未定时诊断新课的衔接断层","why":"不必先想清衔接蓝图就能判断新课该补什么"},"criteria":[{"given":"课程云里已有两门课","then":"报出至少一处衔接断层"}]}'
```

成功时打印 `已创建用户故事 <id>`。服务端会按规格校验，三段缺一、或没有一条能判过的验收，都会返回 `400 invalid_request` 并说明缺什么。

## 核对与管理

列表看 `ID`、`business`、`product`、`name`、`label`：

```bash
qtcloud-operation story list
```

详情输出整条故事的格式化 JSON，含审计键：

```bash
qtcloud-operation story get <id>
```

更新与新建一样吃整份 JSON，替换 `name`、`label`、`story`、`criteria`；`delete` 删整条：

```bash
qtcloud-operation story update <id> --json '<整份故事 JSON>'
qtcloud-operation story delete <id>
```

写是全用户都能写；改和删只认提交者本人，和反馈同一条规矩。

## 常见问题

- 报 `400 invalid_request`：缺 `who`／`what`／`why`，或验收没有 `given`／`then`，按提示补齐后再传；
- 报 `401 authorization_required`：没登录或登录态失效，重新 `qtcloud-auth login`；
- 报 `403 not_author`：这条不是你建的，换本人账号来改删。
