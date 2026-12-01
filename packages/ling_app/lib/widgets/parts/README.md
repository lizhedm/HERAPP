# 共用部件（P0 产出的落地位置）

本目录存放跨屏复用的视觉部件。设计稿里 `scripts/parts.js` 与 `scripts/engine.js`
的每个 builder 对应这里的一个 widget；后续批次只组装、不重写。

## 约定

- 一个文件一个主 widget，文件名用蛇形，类名用大驼峰，后缀 `Ling`（如 `LingAppBarLarge`）。
- 颜色、字号、圆角、间距全部来自 `lib/theme/`（`LingTheme` ThemeExtension 或 token 常量），
  文件里不允许出现字面色值。
- 部件必须同时支持 4 套主题与 3 个断点，禁止在部件里判断具体主题名做特判；
  差异通过主题 token 表达。
- 磨砂玻璃主题的面板必须走真实 `BackdropFilter` + 材质四档，不能用纯色近似。
- 每个部件配一个 `test/widget/parts/<name>_test.dart`，至少覆盖 4 主题的 golden 抽检。

## 必须交付的部件清单

| 部件 | 对应设计稿 builder | 说明 |
| --- | --- | --- |
| `LingAppBar` / `LingAppBarLarge` | `engine.js: appBar()` | 普通与 large/xl 两种；`AppBar.large` 语义 |
| `LingNavBar` / `LingNavRail` | `engine.js: navBar()` / `navRail()` | 手机底部导航、平板/桌面侧栏 |
| `LingStatusBar` | `engine.js: statusBar()` | 系统状态栏占位，按断点 |
| `LingStatusBanner` | `parts.js: statusBar2()` | info/err 等整页状态条 |
| `LingEmptyState` | `parts.js: emptyState()` | 按 kind 区分空态类型 |
| `LingErrorView` | `parts.js: fullError()` | 整页错误，含 meta 与动作 |
| `LingFailedList` | `parts.js: failedList()` | 失败日期列表（H8/A10 复用） |
| `LingField` | `parts.js: field()` | 表单字段壳（label/必填/错误/计数/提示） |
| `LingTextInput` / `LingSelect` / `LingSegmented` / `LingRadioRows` | `field/selectIn/segIn/radioRows` | 表单输入件 |
| `LingSwitchRow` | `parts.js: switchRow()` | 设置类开关行 |
| `LingStars` | `parts.js: starsIn()` | 星级输入 |
| `LingFormFoot` | `parts.js: formFoot()` | 表单底部取消/保存 |
| `LingBottomSheet` | `parts.js: bottomSheet()` | 动作面板（长按菜单） |
| `LingSheetHost` | `parts.js: sheet()` | `showModalBottomSheet` 封装 |
| `LingDraggableSheet` | `parts.js` 中 inspector 段 | `DraggableScrollableSheet` |
| `LingMenu` | `parts.js: menu()` | `showMenu` / 相对定位菜单 |
| `LingDialog` | `parts.js: dialog()` | 确认/删除对话框，危险动作样式 |
| `LingFilterSheet` | `parts.js: filterSheet()` | 筛选弹层（F5/F11 复用） |
| `LingSetRow` | `parts.js: setRow()` | 设置行（H1 复用） |
| `LingPeriodNav` | `parts.js: periodNav()` | 周期切换头（月/年） |
| `LingDocSections` | `parts.js: docSections()` | 说明页分节（H5/H6/H7） |
| `LingThemeTile` | `parts.js: themeTile()` | 主题预览卡（H2） |
| `LingMessageBubble` + 消息形态渲染 | `screens-d.js` D1a/D1b | 12 种消息形态，P4 交付 |
| `LingDayCard` | `engine.js: dayCard()` | 日卡片外壳，P2 交付，P3 填充状态 |
| `LingLineChart` | `engine.js: lineChart()` | 趋势曲线，P7 |
| `LingHeatCalendar` / `LingHeatLegend` | `engine.js: heatCalendar()` / `heatLegend()` | 情绪日历与图例，P7 |
| `LingCover` | `engine.js: coverVars()` | 封面 + 情绪蒙层（--emo-veil），P3 |

## 完成标准

- [ ] 上表全部落地，命名与路径符合约定
- [ ] `/dev/gallery` 页面能在 4 主题下平铺预览全部部件
- [ ] 每个部件有 golden 抽检，`flutter test` 全绿
- [ ] `grep -rn "Color(0x" lib/` 在本目录无结果
