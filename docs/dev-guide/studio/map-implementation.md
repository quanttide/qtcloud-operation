# 地图详情页开发指南

把[地图详情页 UI 描述](map-ui.md)落到代码：数据从哪来、怎么排、改哪里、怎么测。

## 数据契约

两张表拼出一张地图：

| 端点 | 用到的字段 |
| :--- | :--- |
| `/maps` | `id`、`business`、`product`、`updated_at`、`journeys[{id,label,parent}]`、`placements[{story_id,journey_id}]` |
| `/stories` | `id`、`label`（单元格文字），`business`／`product`（故事详情副标题） |

约定：

- `journeys` 顺序即旅程顺序，`parent` 为 `null` 是根位置，可任意深嵌套；
- `placements` 顺序即同一位置内的故事优先级；
- 一个故事只落一个位置（表单与 provider 都拦重复）；
- 地图 id、旅程 id 都是 UUID，前端按字符串处理，不要假设长度或进制。

模型在标准库 `quanttide_operation` 的 `StoryMap`，平台层包装见 `lib/models/platform_story_map.dart`（`business`／`product`／`scope`／`updatedAt` 便捷取值）。

## 文件落位

| 文件 | 职责 |
| :--- | :--- |
| `lib/screens/map_page.dart` | 地图列表：搜索、卡片、新建入口；卡片点击 push 详情 |
| `lib/screens/map_detail_page.dart` | 详情页全部渲染与交互 |
| `lib/widgets/map_form_dialog.dart` | 新建／编辑表单，返回 `MapDraft`（`business`／`product`／`journeys`／`placements`） |
| `lib/widgets/studio_ui.dart` | 顶部标签 `StudioPill`、故事详情用的 `StudioDetailDialog` |
| `lib/services/operation_api.dart` | `fetchMaps`／`createMap`／`updateMap`／`deleteMap`，错误映射见 `_messageFor` |

进入详情时 `MapPage` 已把 `fetchMaps` 与 `fetchStories` 一起取回，`MapDetailPage` 拿的是快照，不自己再请求列表。

## 渲染流程

`MapDetailPage` 的 `build` 是固定的三段结构：

```text
Scaffold（白底）
└ SafeArea
  └ Column（crossAxisAlignment: stretch）
    ├ _header()                 信息栏
    └ Expanded
      └ Column（stretch）
        ├ 提示行「横向：用户旅程顺序　纵向：层级与优先级」
        └ Expanded → Padding(左 24、上 8、右 0、下 24) → _board()
```

`_board()`：

1. `_roots()` 取 `parent == null` 的旅程；一个根都没有时退回全部旅程，避免数据形状异常时画不出东西；
2. `LayoutBuilder` → 横向 `SingleChildScrollView` 套纵向 `SingleChildScrollView`；
3. 内层 `Row(crossAxisAlignment: start)`，每个根旅程一列：

```dart
Container(
  width: 300,
  constraints: BoxConstraints(minHeight: constraints.maxHeight),
  decoration: 白底 + 右边 1px 分隔线,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_journeyBlock(roots[i], 0, i), SizedBox(height: 24)],
  ),
)
```

`_journeyBlock(journey, depth, index)`：

- 子节点用 `parent == journey.id` 现查，**递归渲染**；
- 故事用 `_placementsIn(journey.id)` 按落点顺序取；
- `depth > 0` 给浅底 `Color(0xFFF8FAFC)`，一级给白底；
- 标题：一级是 `01` 式序号 + 14.5px 粗体；下级是 `subdirectory_arrow_right` 图标 + 12.5px；
- 缩进统一按 `18 + depth * 14` 算左内边距；
- 只有 `depth == 0` 且没有故事时补「暂无故事」，不递归补。

`_storyCell(storyId, depth)`：

- `Material` 透明 + `InkWell`（`hoverColor: StudioColors.blueSoft` 半透明）→ 点击 `_openStory`；
- `Container` 上下 11px、左 `18 + depth * 14`、右 18，底部 1px `0xFFF0F2F6` 分隔线；
- 文字 13px；`_storiesById` 查不到时显示「（故事不存在）」，`onTap` 置空。

`_openStory` 用 `StudioDetailDialog` 展示「谁／做什么／为什么」与验收标准，副标题是业务 · 产品，`techMeta` 放 ID。

### 布局硬要求

- 外层两个 `Column` 必须 `crossAxisAlignment: stretch`，否则整张画布会被居中，看起来像弹窗；
- 不要用 `Expanded` 让列等高，也不给画布固定高度，列高由内容决定；
- 不要在外面把子旅程 flatten 成一层再渲染，`_journeyBlock` 自己会递归，flatten 会让同一子位置重复出现；
- 列宽与缩进是常量（300、18、14），改视觉规格只改这几处，不要在 render 时按屏宽重算顺序；
- 横纵滚动共用同一张画布的固有尺寸，别再套 `LayoutBuilder` 去限制宽度。

## 交互与写入

顶部 `_header()`：返回按钮（tooltip「返回」）、标题（`_map.scope`，空时「用户故事地图」）、`StudioPill` 故事数、副标题（旅程段数 + 更新日期）、`PopupMenuButton`（tooltip「地图操作」）两项：编辑、删除。

| 动作 | 实现 |
| :--- | :--- |
| 编辑 | `_edit()`：未登录先提示「写入需要登录，请先在右上角登录。」→ `MapFormDialog(initial: _map, stories: ...)` → `api.updateMap(id, journeys, placements, business, product, token)` → 用返回值 `setState` 替换整张地图 |
| 删除 | `_delete()`：`confirmAction` 二次确认「删除后不可恢复；故事本身不会删除」→ `api.deleteMap` → `Navigator.pop` |
| 点击故事 | `_openStory` 只读弹窗，不经手写接口 |

编辑只提交地图关系；故事内容要进故事详情改。表单里业务与产品必填（一范围一图），重复范围由 provider 回 `409 duplicate_map`。

错误统一走 `showApiError`，`operation_api.dart` 已把常见码映射成中文：`duplicate_map`「这个业务与产品组合已经有地图了」、`quality_rejected`「内容未通过质检」并列出 `violations`、`invalid_request` 带明细、未登录 401。

## 测试

入口 `test/map_page_test.dart`，假后端在 `test/fake_provider.dart`（`mapJson` 与 `/maps` 已 mock）。

要覆盖的点：

1. 列表渲染计数与卡片，点卡片后能看到旅程列与故事单元格（`pumpAndSettle` 后再断言 `find.text('收录反馈')`）；
2. 新建：先填旅程位置名，再「添加落点」并选故事与位置，保存后断言 `backend.maps`；
3. 编辑与删除走右上角菜单，`find.byTooltip('地图操作')` 打开后再点菜单项；
4. 未登录时点编辑提示先登录；
5. 质检拦截时弹窗列出规则键与理由。

`MapFormDialog` 的 `TextFormField` 顺序是位置名、业务、产品（有落点时），下拉索引跟着这个顺序走，测试里别按绝对位置猜错。

## 扩展指引

- 新增旅程字段：先在标准库 `StoryMap` 加字段，再在 `map_form_dialog.dart` 的 `MapDraft` 与 `platform_story_map.dart` 透传，渲染层只读不推导；
- 改列宽／缩进：`_board()` 的 `width: 300`、`_journeyBlock`／`_storyCell` 的 `18 + depth * 14`，同步更新 `map-ui.md` 的尺寸表；
- 加交互（如拖动改顺序）：只改 `placements` 与 `journeys` 的数组顺序，不要在前端生成优先级字段；
- 引用失效的兜底已经放在 `_storyCell`，别在数据层伪造故事名。

## 已知坑

| 现象 | 原因与处理 |
| :--- | :--- |
| 画布整体居中、右侧大片空白 | 外层 `Column` 漏了 `stretch` |
| 同一子位置出现两次 | 外层额外 flatten 了 `journeys`，去掉 flatten |
| 弹窗里地图被压扁 | 用了 `Expanded` 或固定高度，改回内容驱动 |
| 首屏偶发 504 | 网关抖动，非前端问题，重试即可 |
| 地图 id 或旅程 id 显示异常 | 误把 UUID 当旧 hex 处理，按字符串原样透传 |
