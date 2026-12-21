---
name: qtcloud-operation
description: 量潮产品运营云的收录与提炼规程。把口述原话切成一条条反馈入库，再提炼为用户故事、建立关联并整理用户故事地图。当用户要收集或加工反馈、梳理用户故事、管理反馈—故事关联、整理用户故事地图、查看或维护质检规则，或调用 qtcloud-operation 命令的 feedback／story／relation／map／rule 子命令时使用。
---

# qtcloud-operation

运营云把听到的话变成可回查的证据和可验收的结论。三步：原话进反馈，判断进故事，两边靠关联连起来。写入可走命令行 `qtcloud-operation` 或登录后的 studio（`https://studio.operation.cloud.quanttide.com`），默认连生产网关。

## 三层各管什么

- 反馈是原话的容器，只存证据，一字不改。
- 用户故事是结论的容器，只存提炼出的谁、要什么、为什么和验收。
- 关联只记配对，哪条反馈支撑哪条故事，不复制两边正文。
- 用户故事地图把已建档故事排到用户旅程的位置上，只记位置，不抄正文。

原话是证据，故事是结论。证据不加工，结论不冒充证据。

## 准备

写入前登录一次身份云，命令自动复用登录态：

```bash
qtcloud-auth login
qtcloud-auth whoami
```

`list`、`get` 公开可读；`create`、`update`、`delete` 需要登录。默认连 `https://api.quanttide.com/qtcloud-operation`；本地联调带 `--base-url`，令牌可用 `--token` 或环境变量 `QTCLOUD_TOKEN` 覆盖。studio 里在右上角粘贴同一访问令牌即可写入。

反馈、故事和关联的修改与删除只认建档人，账号对不上返回 `403 not_author`，同一批内容用同一账号提交。质检规则是共享标准，登录即可改删，不按建档人限制。

## 收集反馈

只收判断，不收指令。判断说的是软件好不好用、有没有价值；让软件去做某件事的提示词属于使用现场；待办、情绪宣泄、未经转述的第三方意见都不算判断。

一条反馈只承载一处判断，判据是单独拿出来还指得清说的是哪一处体验。切点跟口述者自己的停顿走，也就是换行、分段、说话人换的那口气；不按分句切，也不按你理解的观点切。切碎的代价是指代断裂：一句“同时……”和一句“它……”被分开后，指代对象就无从指认，回查也就废了。

不同判断不合并不重排；一条内部有多句话时用空行分隔，顺序照原样。

加工只做删减，不做改写：可删纯语气词（嗯、呃、那个、就是说），可修语音转写造成的断句错误、口误与错字；不可换词、调语序、补事实、补结论、加标题或写摘要。归类、评分、打标签留到故事侧。自检只有一句：加工完的每一句都能对回原话。

范围标记取栏目名或目录名，不另起名。一次提交一条；同一判断已在库里就配关系，不重复建档。

```bash
qtcloud-operation feedback list
qtcloud-operation feedback create --business <业务> --product <产品> --content "一段原话"
qtcloud-operation feedback get <id>
```

`feedback update <id> --content` 只改正文，`feedback delete <id>` 删整条。

## 提炼用户故事

三段缺一不算故事：说不清谁要，剩下的是需求；说不清要什么，剩下的是口号；说不清为什么，剩下的是待办。

事实只能来自原话或档案，自己补的东西不能混进三段冒充事实；确实需要补的假设写进验收的前提，让别人看得见。

一条故事只讲一个能力，判据是单独打开能说清谁拿到什么、验收能判过或判不过。细节放进验收，不另开故事；入口、确认、多条分解这类具体环节是同一个能力上的约束，各写一条验收就够。一条反馈通常提炼一条故事；反馈里确实装着两件互不相干的能力才拆。

验收写在具体场景里：给定前提、当触发、则应得到结果，没有触发环节可省当；至少一条，每条都能判过或判不过。更完善、更方便、更好用这类话判不了，改成能观察到结果的说法。

`name` 是 `label` 的 slug 形态，`label` 是短名词短语、一行读得完，两者说的是同一条故事。`id` 与四个审计键由服务端生成，不用填。

故事不抄反馈正文，靠关联配对。一条反馈可支撑多条故事，一条故事可由多条反馈支撑；同一对只连一次；断关联不删两头。

```bash
qtcloud-operation story create --business <业务> --product <产品> --json '{"name":"slug","label":"短名","story":{"who":"谁","what":"要什么","why":"为什么"},"criteria":[{"given":"前提","when":"触发","then":"结果"}]}'
qtcloud-operation story list
qtcloud-operation story get <id>
qtcloud-operation story update <id> --json '<整份故事 JSON>'
qtcloud-operation story delete <id>
```

校验由服务端把关：三段缺一或没有能判过的验收返回 `400 invalid_request` 并说明缺什么。

## 建立关联

```bash
qtcloud-operation relation create --feedback <反馈 ID> --story <故事 ID>
qtcloud-operation relation list
qtcloud-operation relation get <id>
qtcloud-operation relation delete <id>
```

两头都必须已建档，否则 `400 invalid_request`；同一对重复连接返回 `409 duplicate_relation`。关联没有 `update`，要换组合先删再建。

## 整理用户故事地图

地图只排已建档的用户故事，不排反馈；只记位置，不抄正文。横轴是用户旅程，`journeys` 的 `parent` 分层、同级按数组顺序从左向右；纵轴是优先级，同一旅程位置下的故事按 `placements` 数组顺序从上向下，不另存优先级数值。地图不存总结或交付切片。

地图与旅程位置的 `id` 是 UUID，落点 `story_id` 用 `story list` 里的故事 ID。落点故事必须已建档，同一故事在一张图里只占一个位置，`parent` 必须指向同图位置且不成环；数组顺序原样落库。地图 `id` 与审计四键由服务端生成。地图没有 `name`、`label`，图名取范围名：`business` 与 `product` 必填，一范围一图，同一业务、同一产品只能有一张图，重复建或改成已有范围返回 `409 duplicate_map`；空旅程位置保留，删图不删故事，改删限建档人。地图写入同样过 `map` target 的质检，判的是旅程骨架与卡片的名称：只送旅程位置路径与落点故事名，不送故事正文。

```bash
qtcloud-operation map create --business <业务> --product <产品> --json '{"journeys":[{"id":"<UUID>","label":"收录反馈","parent":null}],"placements":[{"story_id":"<故事 ID>","journey_id":"<UUID>"}]}'
qtcloud-operation map list
qtcloud-operation map get <id>
qtcloud-operation map update <id> --json '<整份地图 JSON>'
qtcloud-operation map delete <id>
```

## 质检规则

写入反馈、用户故事、关联或用户故事地图前，provider 按目标层的规则调用大模型质检，不合格立即拒绝，不落库。规则是云端的共享标准，不在本地另存副本；写入前先看目标层的当前规则，按规则自检。

```bash
qtcloud-operation rule list --target feedback
qtcloud-operation rule get <id>
qtcloud-operation rule create --target feedback --key feedback.example --title 规则标题 --question '判定问题' --severity hard
qtcloud-operation rule update <id> --target feedback --key feedback.example --title 规则标题 --question '改后的判定问题' --severity hard
qtcloud-operation rule delete <id>
```

规则字段是 `target`（feedback／story／relation／map）、全局唯一的 `key`、`title`、`question`、`severity`（hard／soft，缺省 hard）。`rule list` 可带 `--target` 过滤；`rule update` 整条替换可编辑字段，未给 `severity` 时回落到 hard。重复 `key` 返回 `409 duplicate_rule`。studio 右上角「质检规则」入口同样可查看、过滤、新建、编辑、删除规则。

## 回读与重试

写之前先看列表，写之后回读详情，只信回读，不信返回提示。建档不是幂等的：超时或 5xx 先回读列表确认是否已写入，再决定是否重试，否则一次超时就是两条重复。

写入被质检拦截返回 `422 quality_rejected`，响应里的 `violations` 给出违规规则键和理由；按理由修正内容后再写入，不要绕过规则。质检服务或规则读取失败返回 `503 quality_unavailable`，本次未写入，稍后重试。

常见错误：`401 authorization_required` 重新 `qtcloud-auth login`；`403 not_author` 换建档人账号；`400 invalid_request` 按提示补字段；`409 duplicate_relation`／`409 duplicate_rule` 说明这对关联或这个规则键已存在。

## 合格标准与不合格处理

反馈合格：总条数符合预期，没有重试造成的重复；每条单独能读懂，指代完整；每句能对回原话；同一处判断只有一条记录。反馈不合格：指代断裂的并回同一口气那条；出现改写痕迹的删掉重建，不就地修补；重复建档留一条，其余删除后改配关系。

故事合格：三段齐全；至少一条可判验收；事实可回查原话或档案；至少连回一条支撑反馈；同一能力没有重复建档。故事不合格：缺段退回反馈重提炼，不补空话；验收不可判就改写；混进编造事实的删掉重写；拆得过碎的合并，细节下沉到验收。

## 一次完整流程

1. 先看 `feedback list`、`story list`、`relation list`，确认库里已有什么，避免重复。
2. 读原话，按口述者的停顿切分，只删语气词。
3. 逐条 `feedback create`，再 `feedback get` 回读。
4. 从每条反馈提炼一条故事，`story create` 后 `story get` 回读。
5. 用 `relation create` 把反馈连到故事，用 `relation list` 核对配对。
