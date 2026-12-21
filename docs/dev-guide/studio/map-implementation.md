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
    ├ _appBar()                 56px 信息栏
    ├ Padding(左 24、上 12) → 「用户旅程顺序 →」提示行
    └ Expanded → _canvas()
```

`_canvas()`：

1. `_roots()` 取 `parent == null` 的旅程；一个根都没有时退回全部旅程，避免数据形状异常时画不出东西；根为空则直接出空地图态（「地图还没有组织用户故事」+「编辑地图」按钮，未登录时按钮禁用）；
2. 横向 `SingleChildScrollView` 套纵向 `SingleChildScrollView`，画布内边距 24；
3. 内层 `Row(crossAxisAlignment: start)`，每个根旅程一列，列间距 16：

```dart
Container(
  width: 240,                      // _columnWidth
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    color: Colors.white,
    border: Border.all(color: _nodeLine),
    borderRadius: BorderRadius.circular(4),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(height: 44, ...),  // 序号 + 标题，底部 _rowLine 分隔
      Padding(padding: EdgeInsets.all(10), child: ...),
    ],
  ),
)
```

列高由内容撑开，**不加 `minHeight` 去凑视口高度**。

列内容是两层递归：

- 本层故事：`_placementsIn(journey.id)` 按落点顺序取，每格底部留 6；
- 本层子旅程：`parent == journey.id` 现查，交给 `_childGroup` 递归；
- 既无故事也无子旅程时补一句「暂无故事」（各级都补）。

`_childGroup(journey)`：浅底 `_groupBg`、4px 圆角、内边距 8，标题是 `subdirectory_arrow_right` 图标加 12.5px 文字，里面再排本层故事与更深子组。层级靠嵌套与浅底表达，不再套大卡片。

`_storyCell(storyId)`：

```dart
Padding(
  padding: EdgeInsets.only(bottom: 6),
  child: Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: story == null ? _edit : () => _openStory(story),
      borderRadius: BorderRadius.circular(4),
      hoverColor: StudioColors.blueSoft.withValues(alpha: 0.5),
      child: Container(
        constraints: BoxConstraints(minHeight: 36),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: story == null ? 红半透明 : _nodeLine),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(story?.label ?? '（故事不存在）',
            maxLines: 2, overflow: TextOverflow.ellipsis, ...),
      ),
    ),
  ),
)
```

引用失效的格子用红字红框，外包 `Tooltip`「故事不存在，编辑地图可移除这条引用」，点击直接进编辑表单。

`_openStory` 用 `StudioDetailDialog` 展示「谁／做什么／为什么」与验收标准，副标题是业务 · 产品，`techMeta` 放 ID。

### 布局硬要求

- 外层 `Column` 与列内 `Column` 都要 `crossAxisAlignment: stretch`，否则内容会被居中，看起来像弹窗；
- 不要用 `Expanded` 让列等高，也不给画布或列加 `minHeight`，列高只由内容决定；
- 不要在外面把子旅程 flatten 成一层再渲染，`_childGroup` 自己递归，flatten 会让同一子位置重复出现；
- 列宽 240、列间距 16、分组内边距 10／8、格子间距 6 都是常量，改视觉只改这几处，不要按屏宽重算；
- 横纵滚动共用同一张画布的固有尺寸，别再套 `LayoutBuilder` 限制宽度；
- 故事格子只放 `label`，不塞描述、时间或 ID。

## 交互与写入

顶部 `_appBar()`：返回按钮（tooltip「返回」）、标题（`_map.scope`，空时「用户故事地图」）、`StudioPill` 故事数、副标题（旅程段数 + 更新日期）、`PopupMenuButton`（tooltip「地图操作」）两项：编辑、删除。

| 动作 | 实现 |
| :--- | :--- |
| 编辑 | `_edit()`：未登录先提示「写入需要登录，请先在右上角登录。」→ `MapFormDialog(initial: _map, stories: ...)` → `api.updateMap(id, journeys, placements, business, product, token)` → 用返回值 `setState` 替换整张地图 |
| 删除 | `_delete()`：`confirmAction` 二次确认「删除后不可恢复；故事本身不会删除」→ `api.deleteMap` → `Navigator.pop` |
| 点击故事 | `_openStory` 只读弹窗，不经手写接口 |

编辑只提交地图关系；故事内容要进故事详情改。表单里业务与产品必填（一范围一图），重复范围由 provider 回 `409 duplicate_map`。顺序在同一张表单里调：旅程位置用「上移／下移这个旅程位置」调整列顺序与层级（层级仍由「上层位置」决定）；落点用「上移／下移这个落点」只在同一旅程位置内交换，跨位置的落点不参与。

错误统一走 `showApiError`，`operation_api.dart` 已把常见码映射成中文：`duplicate_map`「这个业务与产品组合已经有地图了」、`quality_rejected`「内容未通过质检」并列出 `violations`、`invalid_request` 带明细、未登录 401。

## 测试

入口两个：`test/map_page_test.dart` 覆盖列表与新建／编辑／删除，`test/map_detail_page_test.dart` 覆盖详情页本身；假后端在 `test/fake_provider.dart`（`mapJson` 与 `/maps` 已 mock，`mapJson` 里「配对反馈」是「整理故事」的子位置）。

要覆盖的点：

1. 列表渲染计数与卡片，点卡片后能看到旅程列与故事单元格（`pumpAndSettle` 后再断言 `find.text('收录反馈')`）；
2. 空地图给「地图还没有组织用户故事」与「编辑地图」入口；
3. 失效引用渲染「（故事不存在）」并带提示，点击进编辑；
4. 编辑时「下移这个旅程位置」后保存，落库顺序跟着变；
5. 点击故事格子打开故事详情（「故事描述」与「谁」可见）；
6. 新建：先填旅程位置名，再「添加落点」并选故事与位置，保存后断言 `backend.maps`；
7. 编辑与删除走右上角菜单，`find.byTooltip('地图操作')` 打开后再点菜单项；
8. 未登录时点编辑提示先登录；质检拦截时弹窗列出规则键与理由。

`MapFormDialog` 的 `TextFormField` 顺序是位置名、业务、产品（有落点时），下拉索引跟着这个顺序走，测试里别按绝对位置猜错。

## 扩展指引

- 新增旅程字段：先在标准库 `StoryMap` 加字段，再在 `map_form_dialog.dart` 的 `MapDraft` 与 `platform_story_map.dart` 透传，渲染层只读不推导；
- 改列宽／间距：`_columnWidth`、`_columnGap`、画布内边距与分组内边距都在 `map_detail_page.dart` 顶部常量里，同步更新 `map-ui.md` 的尺寸表；
- 加交互（如拖动改顺序）：只改 `placements` 与 `journeys` 的数组顺序，不要在前端生成优先级字段；
- 引用失效的兜底已经放在 `_storyCell`，别在数据层伪造故事名。

## 已知坑

| 现象 | 原因与处理 |
| :--- | :--- |
| 画布整体居中、右侧大片空白 | 外层 `Column` 漏了 `stretch` |
| 同一子位置出现两次 | 外层额外 flatten 了 `journeys`，去掉 flatten |
| 各列被拉成等高、底部一片空 | 给列或画布加了 `minHeight`／`Expanded`，改回内容驱动 |
| 故事格子看起来像按钮 | 加了阴影、大圆角或填充色，回到 1px 边框 + 4px 圆角 + 白底 |
| 首屏偶发 504 | 网关抖动，非前端问题，重试即可 |
| 地图 id 或旅程 id 显示异常 | 误把 UUID 当旧 hex 处理，按字符串原样透传 |
