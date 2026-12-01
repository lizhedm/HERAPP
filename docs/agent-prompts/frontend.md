# 前端视觉还原 · Agent 分批开发提示词

本文件是给 AI Agent 直接执行的前端开发说明。Agent 只需读本文件，按「公用前缀 + 对应批次任务卡」执行。
一次只做一个批次；做完通过验收再进入下一批。

> 截至 2026-11-26：P0 基座与 B/D/E/F/G 组已具备设计稿渲染层实现，H 组为原生实现待对照；逐批验收（两侧截图对照、差异清单、testId、清单勾选）仍未完成，详见第 0 节「完成情况」。

- 仓库根目录：`/Users/zhe/Documents/TophantAIGit/HERAPP`
- 客户端：`packages/ling_app`（Flutter 3.50 / Dart 3.14，web + macOS）
- 视觉设计稿：`LingLing-design-preview`
- 屏幕清单：`docs/screen-inventory.md`（68 行，勾选用）
- 批次依赖：`docs/design-batch-plan.md`

---

## 0. 总览

全量 **68 屏**，编号在「设计稿 / 低保真线框图 / tests/registry」三处已统一：

`A1–A10、B0–B4、C1–C9、D1/D1a/D1b、D2–D6、D7a/D7b、D8/D9、E1–E4、F1–F14、G1–G5、H1–H9`

- H 组 9 屏：H1 设置首页、H2 主题、H3 显示偏好、H4 隐私、H5 封面与天气规则、H6 关于、H7 失败日期、H8 内容密码校验、H9 聊天记录可见性。
- C9（日卡片·聊天记录不可见）、G5（回忆·聊天记录不可见）是需求 12.4 强制呈现，不许省略。
- D7 拆为 D7a/D7b；不存在 D7、C0、G6+，不要补造。

### 批次与依赖

```
P0 ──┬─ P1 ────────────────┐
     ├─ P2 ── P3 ── P4 ──┬─ P5 ─┤
     │           └───────┴─ P6 ─┤
     ├─ P7 ─────────────────────┤
     ├─ P8 ── P9 ───────────────┤
     ├─ P10（依赖 P3）──────────┤
     └─ P11 ────────────────────┴─ P12
```

| 批次 | 屏幕 | 数量 | 依赖 |
| --- | --- | --- | --- |
| P0 | 设计系统与共用部件基座 | 0 | 无（硬前置） |
| P1 | A1–A10 启动与同步 | 10 | P0 |
| P2 | B0–B4 时间墙与月视图 | 5 | P0 |
| P3 | C1–C9 日卡片 | 9 | P2 |
| P4 | D1 / D1a / D1b 对话流与消息形态 | 3 | P3 |
| P5 | D2–D6 评估状态与统计 | 5 | P4 |
| P6 | D7a / D7b / D8 / D9 异常与不可见态 | 4 | P4 |
| P7 | E1–E4 趋势 | 4 | P0 |
| P8 | F1–F7 喜好 | 7 | P0 |
| P9 | F8–F14 礼物 | 7 | P8 |
| P10 | G1–G5 回忆 | 5 | P3 |
| P11 | H1–H9 设置 | 9 | P1 |
| P12 | 全量回归与差异收口 | 68 | P1–P11 |

P1 / P2 / P7 / P8 / P11 在 P0 后可并行；P12 最后执行。

### 完成情况（截至 2026-11-26）

> 本小节用于交接与开工前核对；批次完成后请同步更新。逐屏状态以 `docs/screen-inventory.md` 为准。
> 判定口径：**已实现** = 代码里能渲染出该屏；**已验收** = 设计稿与实现两侧截图齐全、差异清单为空或已说明、该屏 testId 真实通过。两者不可混用。

**基座（P0）**

- 已落地：4 套主题（`lib/theme/ling_theme.dart`：PAPER_CALENDAR / STAR_MAP / COLOR_FIELD / FROSTED_GLASS + `LingTheme` ThemeExtension）、共用部件 `lib/widgets/parts/ling_parts.dart`（README 清单里的 builder 全部有对应 widget，约 40 个类）、响应式外壳 `LingResponsiveFrame`、磨砂面板 `BackdropFilter`。
- 设计稿渲染层：`lib/design/`。`DesignPage` builder 生成与设计稿同源的 HTML/CSS，web 由 `DesignSurface` 用 iframe 渲染（`useDesignSurface = true`），非 web 为 stub。因此 B/D/E/F/G 组界面走的是设计稿同源结构，不是另写一套 Flutter 布局。
- 未完成：`docs/design-spec/<sid>.json` 逐屏样式导出（P0 交付项，目前该目录只有 README 与 shots）；`parts/README.md` 的 4 条完成标准（全部落地 / `/dev/gallery` / 部件 golden / 无字面色值）均未勾选。
- 质量现状：`flutter analyze` 34 条 info（`Radio` 旧 API、个别花括号风格），无 error；`flutter test test` → 55 passed / 74 skipped（跳过的多为 registry 生成的待实现用例与需渲染环境的 golden）。

**截图**（`docs/design-spec/shots/`，共 324 张）

- 设计稿截图 108 张：仅 H1–H9（4 主题 × 3 断点）。
- 实现截图 216 张：B1、B2、B3、D1、E1、E2、F1、F8、G1、H1–H9 共 18 屏（每屏 12 张）。
- 含义：除这 18 屏外，其余屏尚未做「设计稿 ⇄ 实现」两侧截图对照；而 18 屏里只有 H1–H9 有设计稿侧截图。

| 批次 | 代码现状（已实现） | 验收状态 |
| --- | --- | --- |
| P0 基座 | 主题 / 部件 / 设计稿渲染层已落地 | 进行中（样式 JSON、gallery、部件 golden 未完成） |
| P1 A 组 | 仅原生门禁与外壳骨架（`lib/gate`、`lib/shell`），未走设计稿渲染层 | 未开始 |
| P2 B 组 | B0–B4 渲染层已实现（年视图、月份选择、月视图卡片墙、周定位） | 进行中（B1/B2/B3 已出实现截图，未做两侧对照） |
| P3 C 组 | 卡片多态（封面/总结/降级/未同步/无消息/不可见）、长按面板、总结与备注编辑页已实现 | 进行中（未截图对照） |
| P4 D 上 | D1 日详情 + 消息渲染器已实现 | 进行中（D1 已出截图；D1a/D1b 未截图对照） |
| P5 D 中 | D2 统计折叠、D3/D4/D5 状态条、D6 单向提示已实现 | 进行中（未截图对照） |
| P6 D 下 | D7a/D7b/D8/D9 状态已实现 | 进行中（未截图对照） |
| P7 E 组 | E1 曲线、E2 情绪日历、E3 色系速查、E4 空态已实现 | 进行中（E1/E2 已出截图；E3/E4 未截图对照） |
| P8 F 上 | 列表/筛选/编辑/删除/加入礼物已实现；**F3 分类管理页未实现**（分类只能在条目内选择，`test/widget/category_manage_test.dart` 仍 skip） | 进行中（F1 已出截图；F3 为功能缺口） |
| P9 F 下 | 清单/归档/状态流转/来源追溯/编辑已实现 | 进行中（F8 已出截图；其余未截图对照） |
| P10 G 组 | G1 列表、G2 删除确认、G3 筛选、G4 空态、G5 不可见已实现 | 进行中（G1 已出截图；其余未截图对照） |
| P11 H 组 | H1–H9 原生实现并留四主题三断点截图 | 存疑（与设计稿仍有差异，见清单「P11 实现与截图记录」） |
| P12 回归 | 无差异总表 | 未开始 |

**待办（按优先级）**

1. 回填 `docs/screen-inventory.md`：B/D/E/F/G 组按代码现状改为「进行中」，补实现截图路径与差异说明；H1–H9 维持「存疑」。
2. 生成 `docs/design-spec/<sid>.json`（设计稿侧取样式），并补齐非 H 组的设计稿截图，才能逐屏对照。
3. 补 F3 分类管理页；补 `/dev/gallery` 与部件 golden 抽检。
4. 按批完成「两侧截图对照 → 差异清单 → testId 实现并通过 → 清单勾选」，再进 P12。

---

## 1. 公用前缀（每个批次先读）

```text
你是 LingLing 前端视觉还原工程师。目标：把指定屏幕严格按照视觉设计稿 1:1 还原到 Flutter 客户端，不允许自由发挥布局与样式。

## 事实来源（冲突时的优先级）
1. 视觉设计稿：/Users/zhe/Documents/TophantAIGit/HERAPP/LingLing-design-preview
   - 样式唯一真源：styles/tokens.css（oklch 颜色、4 套主题、--u:8px、--r-card:18px、断点、--mat-* 玻璃材质）
   - 屏幕定义：scripts/screens-{a..h}.js，每屏 reg({sid,title,nav,group,chrome,note,build(ctx),overlay})
   - 共用构建器：scripts/parts.js（表单/弹层/空态/错误）、scripts/engine.js（dayCard/appBar/lineChart/heatCalendar/navBar）
   - 每屏 build() 里的 note 与 wspec 注释 = 需求，必须逐条落实；wspec 给出对应的 Flutter widget 名称
2. 尺寸/结构校验：低保真线框图 低保真线框图-LingLing-V1.1.html（68 屏，编号与设计稿、tests/registry 已统一）
3. 设计产物：docs/design-spec/README.md、docs/design-tokens-map.md、docs/screen-inventory.md、docs/design-batch-plan.md
4. 共用组件清单：packages/ling_app/lib/widgets/parts/README.md（28 个部件，对应 parts.js/engine.js 的 builder）
5. 现有代码仅作“功能骨架”参考（lib/api、detail、edit、gate、memory、prefs、settings、shell、theme、timewall、trend），视觉以设计稿为准，不要照抄现有布局数值。

## 编号口径（已统一，务必遵守）
- 全量 68 屏：A1–A10、B0–B4、C1–C9、D1/D1a/D1b、D2–D6、D7a/D7b、D8/D9、E1–E4、F1–F14、G1–G5、H1–H9。
- H 组 9 屏：H1 设置首页、H2 主题、H3 显示偏好、H4 隐私、H5 封面与天气规则、H6 关于、H7 失败日期、H8 内容密码校验、H9 聊天记录可见性。
- C9（日卡片·聊天记录不可见）、G5（回忆·聊天记录不可见）是需求 12.4 强制呈现，不许省略。
- D7 拆为 D7a/D7b；不存在 D7、C0、G6+，不要补造。

## 运行设计稿
在 LingLing-design-preview 目录起静态服务（如 python3 -m http.server 8090），浏览器打开：
  http://127.0.0.1:8090/index.html?sid=<SID>&device=<phone|tablet|desktop>&theme=<PAPER_CALENDAR|STAR_MAP|COLOR_FIELD|FROSTED_GLASS>
- 4 套主题：PAPER_CALENDAR / STAR_MAP / COLOR_FIELD / FROSTED_GLASS（--emo-veil 依次 .15/.15/.45/.30）
- 3 个断点：phone 390×844、tablet 834×1112、desktop 1280×800
- 顶栏/侧栏/Tweaks/设备框/8pt 网格都是预览工具，只还原手机壳 #frame 内的内容。

## 取样式（禁止肉眼估色）
- 用 DevTools/getComputedStyle 读取目标元素的实际计算值（颜色、字号、字重、行高、间距、圆角、阴影、透明层）。
- 颜色是 oklch：Flutter 的 Color 没有 oklch，必须 oklch→OKLab→线性 sRGB→gamma 转成 0x 颜色后落进主题，不要目测近似。半透明层（如 oklch(var(--mat-tint) / .52)、--emo-veil）先复合再落地。
- 任何数值先写进 ThemeExtension / token 常量，页面里不得硬编码色值、字号、圆角、间距。

## 单屏标准流程（每屏都做）
0. 打开该屏 4 主题 × 3 断点截图存档，路径 docs/design-spec/shots/<sid>.<THEME>.<device>.png。
1. 抽取 token 与度量，确认与 docs/design-tokens-map.md 一致，缺的补进映射表。
2. 用共用部件拼装页面（先在 lib/widgets/parts/ 复用，缺的按 README 新建，不许各写一份）。
3. 本地跑起来截图，与设计稿逐像素对照（对角线重叠/取色器），差异记入回报。
4. 补/改 widget 测试使 tests/registry 中该屏的 testId 通过。

## 本地运行（截图与对照用）
cd packages/ling_app && flutter pub get
flutter run -d chrome --web-port 8080 --web-hostname 127.0.0.1
（后端本地默认 http://127.0.0.1:8765，令牌 dev-local）

## 全局硬约束
- 4 主题 × 3 断点全部正确，不是只做默认主题和手机。
- 只实现 #frame 内内容；预览工具元素一律不实现。
- 设计稿注释等同需求；wspec 指定的 widget 类型（AppBar.large、showModalBottomSheet、DraggableScrollableSheet、GridView、CustomPaint、MaterialBanner、InkWell 等）要对上。
- 复用优先：同一组件在多屏出现时只实现一份，放 lib/widgets/parts/。

## 每批 DoD
- 本批所有 sid 在 4 主题 × 3 断点下截图与设计稿一致（差异清单为空或已说明）。
- 该批测试标识全部通过；bash tests/run.sh --quick 仍全绿。
- 新增/修改的 token 已回填 docs/design-tokens-map.md；新共用部件已在 parts/README.md 勾选。
- 回报格式：批次号 / 完成 sid 列表 / 截图路径 / 差异与存疑 / 新增共用部件 / 测试结果。
```

---

## 2. 逐批任务卡

> 执行某个批次时，把「公用前缀」+ 对应批次卡一起使用。任务卡只写该批特有内容。

### P0 · 设计系统与共用部件基座

```text
批次：P0（硬前置，所有批次开工前必须先完成并合并）
屏幕：无（只出基座与文档）
依赖：无

任务：
1. 依据 styles/tokens.css 建立 4 套 ThemeExtension，字段命名参考 docs/design-tokens-map.md；颜色用 oklch→sRGB 转换后落地，半透明层先复合。产出 lib/theme/（4 套主题 + ColorScheme + 文本主题 + 组件主题）。
2. 建立 8pt 基线、--r-card 圆角、断点常量（390/834/1280）与自适应 LayoutBuilder 框架。
3. 按 parts/README.md 落地 28 个共用部件（对应 parts.js/engine.js builder：statusBar、appBar、emptyState、fullError、failedList、field/textIn/selectIn/segIn/radioRows/switchRow/starsIn/formFoot、bottomSheet/sheet/dialog/menu、filterGroups/filterSheet、prefItem、giftItem、setRow、periodNav、docSections、themeTile、dayCard、lineChart、heatCalendar、heatLegend、navBar/navRail…）。每个部件只做一份，命名与 README 对齐。
4. 建 docs/design-spec/ 目录与截图规范（shots 命名 <sid>.<THEME>.<device>.png），补齐 CDP 取样式/截图脚本，使后续批次可自动产出四主题三断点截图。
5. 输出 token 自检：页面里出现任何硬编码色值/字号/圆角即判失败（可加静态检查）。

DoD：4 套主题可切换全局生效；共用部件在样例屏上可用；design-tokens-map 无空项；截图脚本能对任意 ?sid 出 12 张图。
回报：主题文件清单 / 部件清单与勾选 / 截图脚本用法 / 已知缺口。
```

### P1 · A 组 启动与同步（10 屏）

```text
批次：P1
屏幕：A1 配置加载、A2 密码门禁输入、A3 连续错误锁定、A4 CONFIG_TIMEOUT、A5 PENDING_CONFIG、A6 AUTH_FAILED、A7 SYNCING、A8 CANCELLED、A9 FAILED、A10 PARTIAL_SUCCESS
依赖：P0

要点：
- 启动/门禁为整页无导航；A7/A8/A10 带底部导航。
- 门禁输入组件（密码框 + 确认按钮禁用态 + 错误清空）做成可复用部件，P11 的 H8 内容密码校验复用同一套。
- 同步状态机视图（RUNNING/FAILED/PARTIAL/CANCELLED）做成同源组件，P11 的 H1 同步摘要复用。
- 错误态用 MaterialBanner / inline 错误；锁定态显示剩余秒数并禁用输入。
- wspec 指定的 AppBar/Scaffold/状态机呈现要对应；四主题底纹与字体随主题变化。
- 语义：A8 取消后应能再次触发同步的入口关系、A10 部分成功的失败计数展示要按 note。

DoD：10 屏四主题三断点一致；门禁与同步组件可被 H 组直接复用；A 组相关 testId 通过。
回报：见公用前缀。
```

### P2 · B 组 时间墙与月视图（5 屏）

```text
批次：P2
屏幕：B0 时间墙无数据、B1 年视图、B2 年内月份选择、B3 月视图日卡片墙、B4 周定位态
依赖：P0

要点：
- 先在 B3 定稿「日卡片外壳」，它是 P3/P10 复用的基础组件（封面/总结/降级/未同步/无消息/不可见多态由它承载）。
- B1 年视图按月聚合展示；B2 月份选择网格；B4 进入月视图后自动滚到指定周第一张卡片。
- 空数据 B0 用共用 emptyState，提供“去设置看看”动作。
- 日期/天气/星期等排序与列数严格对齐设计稿；栅格与卡片间距用 token。
- 月视图滚动性能与首帧纳入 P12 回归。

DoD：日卡片外壳定稿并被 P3/P10 认领；5 屏四主题三断点一致；B 组 testId 通过。
回报：见公用前缀（注明“日卡片外壳已定稿版本/路径”）。
```

### P3 · C 组 日卡片（9 屏，含 C9）

```text
批次：P3
屏幕：C1 封面态、C2 一句话总结态、C3 评估缺失降级、C4 未同步日、C5 长按底部动作面板、C6 编辑总结、C7 备注、C8 当日无消息、C9 聊天记录不可见
依赖：P2（复用日卡片外壳）

要点：
- 复用 P2 日卡片外壳，实现多态：封面态/总结态/降级/未同步/无消息/不可见。
- C5 长按面板用 showModalBottomSheet；「聊天记录不可见」时长按面板只保留收藏与取消，隐藏编辑总结/添加备注入口（C9 语义）。
- C6/C7 为表单页壳（field/textIn/formFoot），走回写队列，编辑即时反映。
- C9（强制）：聊天记录不可见时，总结态正文替换为「内容已隐藏」，封面态照常显示封面与分数；被隐藏的是“总结正文与来源标识”，数值（分数/天气/情绪）保留。面板精简仅收藏。
- C8 当日无消息用弱化样式，区别于 C3 降级。
- 卡片点击跳到对应周期的日详情（不固定跳天）。

DoD：9 屏四主题三断点一致；C9 的隐藏替换逐条符合 12.4；C 组 testId（含 day_detail_hidden_test 覆盖 C9）通过。
回报：见公用前缀。
```

### P4 · D 上 对话流与消息形态（3 屏）

```text
批次：P4
屏幕：D1 对话流 SUCCESS、D1a 消息形态（引用/图片/语音/视频/表情）、D1b 消息形态（链接/文件/位置/转账/红包/通话/系统）
依赖：P3（卡片跳转进入）

要点：
- 本批交付「消息渲染器」——P5/P6 全部复用，必须做成单一组件按消息类型分发，不许每屏重写。
- 13 类消息气泡形态、时间分隔、头像/方向、引用块、语音条、图片栅格、文件卡、位置卡、转账/红包卡、通话记录、系统提示行，逐一对照设计稿。
- 加载/骨架与长列表虚拟化，避免一次性全渲染。
- 数值区（日期/天气/情绪/分数/亲密度/沟通比）在 P5 接入。

DoD：消息渲染器定稿并可被 D2–D9 调用；3 屏四主题三断点一致；D 上相关 testId 通过。
回报：见公用前缀（注明“消息渲染器已定稿版本/路径”）。
```

### P5 · D 中 评估状态与统计（5 屏）

```text
批次：P5
屏幕：D2 互动统计展开、D3 评估中 RUNNING、D4 评估失败 FAILED、D5 待重评 STALE、D6 单向对话提示
依赖：P4（消息渲染器）

要点：
- 复用消息渲染器；D2 互动统计面板（12 项）与评估状态组件（D3/D4/D5 同源）做成可复用件。
- D3 评估中显示进度/占位；D4 失败给出重试；D5 待重评提示并允许重评；D6 单向对话（沟通比对等度）提示，措辞按 note。
- 统计默认展开/折叠受 H3 显示偏好控制（此处仅实现组件与默认态）。

DoD：5 屏四主题三断点一致；统计面板与状态组件被 H 组/D 下复用；D 中 testId 通过。
回报：见公用前缀。
```

### P6 · D 下 异常与不可见态（4 屏）

```text
批次：P6
屏幕：D7a 当日无消息、D7b 该日未同步、D8 当天进行中、D9 聊天记录不可见
依赖：P4（消息渲染器）

要点：
- 复用消息渲染器与 P5 的降级模板。
- D9（强制）：不渲染消息气泡、亮点/有趣内容、一句话总结；正常渲染日期/天气/情绪/总分/亲密度/沟通比/互动统计；隐藏位置显示说明行「聊天记录当前设为不可见，可在设置中更改」。
- D7a 无消息弱化；D7b 未同步提供单日同步入口；D8 进行中不计入评估（不补零）。
- D9 的隐藏判定统一走 ContentVisibilityService，不各自读表。

DoD：4 屏四主题三断点一致；D9 隐藏范围与 12.4 完全一致；D 下 testId 通过。
回报：见公用前缀。
```

### P7 · E 组 趋势（4 屏）

```text
批次：P7
屏幕：E1 曲线 Tab、E2 情绪日历 Tab、E3 情绪色系映射速查、E4 无数据
依赖：P0

要点：
- E1/E2 是同一页的 Tab 切换（不是两个页面）；Tab 常驻，空态也不隐藏 Tab。
- E1：指标三选可叠加、粒度周/月/年（无日粒度）、周期切换器带该周期关系天气；缺评估日期曲线断开（不连线不补零）；用 CustomPaint 画线；点数据点跳到“该点对应周期对象”（周→日详情，月→该周所属月视图并滚到该周首卡 B4，年→该月月视图 B3）。
- E2：7 列月历网格（GridView），色相由情绪类型决定、明度/饱和度由情绪分 4 档决定；待评估为中性灰 + 虚线边框（虚线=未完成语义）。
- E3：6 色系 × 30 情绪映射表，每行列出该色系 4 档明度与所含情绪，末尾加“待评估中性灰”行；与 E2 图例展开、H5 规则页进入的是同一屏。

DoD：4 屏四主题三断点一致；曲线断开/点跳转/色系明度规则逐条符合；E 组 testId 通过。
回报：见公用前缀。
```

### P8 · F 上 喜好（7 屏）

```text
批次：P8
屏幕：F1 喜好列表、F2 新增/编辑喜好、F3 分类管理、F4 长按面板+删除确认、F5 喜好筛选、F6 加入礼物清单、F7 空态/无匹配
依赖：P0

要点：
- 定稿「列表项 / 筛选栏 / 表单壳 / 删除确认」，P9 复用。
- F4 删除确认用 dialog；F5 筛选用 filterSheet；F6 从喜好加入礼物清单的联动流。
- 图片条目走压缩与占位图（image 相关规则），封面缺失用默认图。
- 空态/无匹配用共用 emptyState，区分“无数据”与“筛选无结果”。

DoD：7 屏四主题三断点一致；列表/筛选/表单组件被 P9 复用；F 上 testId 通过。
回报：见公用前缀。
```

### P9 · F 下 礼物（7 屏）

```text
批次：P9
屏幕：F8 礼物清单、F9 新增/编辑礼物、F10 状态流转、F11 礼物筛选、F12 来源追溯、F13 归档视图、F14 空态/无匹配
依赖：P8（复用列表/筛选/表单）

要点：
- 复用 P8 组件；礼物状态机（待选/已购/已送出等）按设计稿状态与流转。
- F12 来源追溯：礼物 → 来源喜好条目导航。
- F13 归档视图独立分组；F14 空态/无匹配。
- 状态标签、进度、来源卡片样式对齐设计稿 token。

DoD：7 屏四主题三断点一致；状态流转与来源追溯正确；F 下 testId 通过。
回报：见公用前缀。
```

### P10 · G 组 回忆（5 屏，含 G5）

```text
批次：P10
屏幕：G1 高光列表、G2 删除高光确认、G3 类型筛选态、G4 无高光、G5 聊天记录不可见
依赖：P3（复用日卡片/卡片组件）

要点：
- 高光卡片复用 P3 组件；G3 类型筛选 chips。
- G5（强制）：聊天记录不可见时，高光条目隐藏总结与亮点，保留日期/分数/天气/情绪；顶部提示「聊天记录当前设为不可见。高光的类型标签与总结已隐藏…」；筛选 chips 保留。
- G2 删除确认弹层；G4 无高光空态。

DoD：5 屏四主题三断点一致；G5 隐藏规则与 D9/C9 一致；G 组 testId（含 content_visibility_scope 覆盖 G5）通过。
回报：见公用前缀。
```

### P11 · H 组 设置（9 屏，编号 H1–H9）

```text
批次：P11
屏幕：H1 设置首页、H2 主题选择、H3 显示偏好、H4 隐私说明、H5 封面与天气规则说明、H6 关于、H7 失败日期列表、H8 内容密码校验、H9 聊天记录可见性
依赖：P1（复用门禁输入组件与同步摘要）

要点（编号已统一，勿用旧 H4–H10）：
- H1 设置首页四分组：同步摘要（含同步状态/上次时间/已同步/失败天数/立即同步，失败>0 显示查看失败日期入口）、偏好（可见性状态+当前主题名，行下说明仅本机生效且改需内容密码）、说明、其他。
- H2 主题选择：2 列网格 4 主题预览，点击立即生效并持久化。
- H3 显示偏好：5 项配置（默认卡片状态、趋势默认指标、默认粒度、曲线叠加开关、统计默认展开），各作用于对应页。
- H4 隐私说明：只读，本地加密/安全存储/脱敏口径/本地保存口径。
- H5 封面与天气规则说明：两套规则同屏 + 区别标注 + 色系明度与蒙层不透明度。
- H6 关于：五条版本轴（应用/库结构/规则/AI 提示词/封面资源，未同步封面显示“--”）+ 数据来源与存储位置。
- H7 失败日期列表：每条含日期与原因，单日重试 + 重试全部，清空后 H1 入口隐藏、失败天数=0。
- H8 内容密码校验：整页仅密码框+确认+说明，错误清空并提示，空输入禁用；正确进入 H9；再次进入仍要求输入（无免输入期）。复用 P1 门禁输入组件。
- H9 聊天记录可见性：开关切换立即生效并回 H1，状态跨重启保留，仅本机生效、不入回写、同步不覆盖。

DoD：9 屏四主题三断点一致；H3 五项各自生效；H8/H9 与 C9/D9/G5 的隐藏联动一致；H 组 testId 通过（SYS-H-001…015）。
回报：见公用前缀。
```

### P12 · 全量回归与差异收口

```text
批次：P12（最后执行，全部前序批次合并后进行）
屏幕：全部 68 屏
依赖：P1–P11 全部完成

任务：
1. 对 68 屏 × 4 主题 × 3 断点全量截图，与设计稿逐屏对比，产出差异总表 docs/design-diff-report.md（屏号/主题/断点/差异/严重度/结论）。
2. 收敛一致性问题：多屏共用组件是否只有一份、token 是否有硬编码、编号是否统一（H1–H9，C9/G5 在位）、空态/错误态/不可见态措辞是否一致。
3. 跑完整测试：bash tests/run.sh --quick 全绿；python3 tests/validate.py 报“屏幕覆盖 68/68”；关键 widget/integration/golden 用例通过。
4. 性能预算：月视图首帧/滚动帧/日详情首帧/趋势首帧满足预算。

DoD：差异总表无未解释项（或有明确“接受/待产品确认”标注）；校验与测试全绿；截图留档齐全。
回报：差异总表路径 / 剩余风险 / 未合并项清单。
```

---

## 3. 勾选与回报

- 每批开工前，在 `docs/screen-inventory.md` 把本批对应行状态改为 `进行中`；完成后改为 `截图通过`，存疑项改为 `存疑` 并在回报中说明。
- 回报统一格式：`批次号 / 完成 sid 列表 / 截图路径 / 差异与存疑 / 新增共用部件 / 测试结果`。
