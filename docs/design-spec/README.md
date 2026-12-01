# 设计规格导出（P0 产物目录）

本目录存放**从设计稿真实渲染中提取的精确样式**。它是 P0 批次的产出，也是后续所有批次
"照设计稿还原"的唯一数值依据。禁止手填、目测或截图吸色。

## 目录约定

```
docs/design-spec/
├── README.md                    # 本文件
├── <sid>.json                   # 每屏一份，含 4 主题 × 3 断点全部节点
└── shots/
    ├── <sid>.<THEME>.<device>.png      # 设计稿截图
    └── <sid>.<THEME>.<device>.impl.png # Flutter 实现截图（对照用）
```

- `<sid>`：屏幕编号，如 `B3`、`D1a`、`H9`，与 `docs/screen-inventory.md` 一致。
- `<THEME>`：`PAPER_CALENDAR` / `STAR_MAP` / `COLOR_FIELD` / `FROSTED_GLASS`。
- `<device>`：`phone`（390×844）/ `tablet`（834×1112）/ `desktop`（1280×800）。

## 导出方式（推荐）

设计稿支持 URL 直达，可直接用 headless Chrome + CDP 批量取样式与截图：

```bash
cd LingLing-design-preview && python3 -m http.server 9000
# 取样式与截图的目标 URL
http://127.0.0.1:9000/index.html?sid=B3&device=phone&theme=PAPER_CALENDAR
```

对 `#frame` 内每个可见节点执行 `getComputedStyle`，记录下表字段。
同一屏在 4 主题 × 3 断点下都要采，节点按选择器 + 文本片段稳定识别。

## JSON 结构

```jsonc
{
  "sid": "B3",
  "title": "月视图 · 日卡片墙",
  "theme": "PAPER_CALENDAR",
  "device": "phone",
  "viewport": { "width": 390, "height": 844, "dpr": 2 },
  "sourceUrl": "http://127.0.0.1:9000/index.html?sid=B3&device=phone&theme=PAPER_CALENDAR",
  "nodes": [
    {
      "selector": ".card",
      "text": "14 周六 期待 84",
      "widget": "DayCard",            // 取自设计稿 wspec 标注；无标注则按角色命名
      "rect": { "x": 0, "y": 120, "w": 179, "h": 226 },
      "typography": {
        "fontFamily": "Noto Serif SC",
        "fontSize": "20px",
        "fontWeight": "700",
        "lineHeight": "1.4",
        "letterSpacing": "-0.01em",
        "color": "oklch(23% .018 60)"
      },
      "box": {
        "padding": "16px",
        "margin": "0 0 8px 0",
        "gap": "8px",
        "borderRadius": "18px",
        "border": "1px solid oklch(80% .016 72)",
        "boxShadow": "0 1px 0 oklch(87% .012 76)"
      },
      "colors": {
        "background": "oklch(98.4% .008 85)",
        "foreground": "oklch(23% .018 60)",
        "accent": null
      },
      "notes": "封面态；蒙层 --emo-veil 15%"
    }
  ]
}
```

字段要求：

- 数值保留 CSS 原值（含 `oklch()`、`px`、`em`、`rem`），换算与取整在 Flutter 侧完成并留注释。
- `rect` 用 CSS 像素、缩放为 1 时的值；不同断点分别存。
- 有 `wspec` 标注的节点必须填 `widget`（设计稿里已给出 `AppBar.large`、
  `showModalBottomSheet`、`DraggableScrollableSheet`、`HighlightType` 等 Flutter 名称）。
- 无法从样式判断的意图写进 `notes`，例如"压在半透明暗衬上保证插画上的可读性"。

## 截图要求

- 视口严格按断点尺寸，`deviceScaleFactor` 固定（建议 2），关闭系统字体缩放。
- 截图前必须等字体加载完成（`document.fonts.ready`）并关闭动画。
- 截图文件名严格按上面的约定，供 P12 全量回归脚本直接配对比较。

## Web 客户端

时间墙、趋势、喜好礼物和回忆的主页面使用浏览器渲染。Flutter 将
`LingLing-design-preview/styles/` 中的 `tokens.css`、`device.css`、
`components.css`、`parts.css` 和 `glass.css` 原样打包至应用资源。
样式修改在设计稿目录维护，通过 `packages/ling_app/assets/design_styles`
链接进入构建。实际页面从 Dart 的应用数据生成，截图使用模拟数据。

B1、B2、B3、D1、E1、E2、F1、F8、G1 已按四套主题和三种尺寸留存实现截图。

深层页面复用原始 CSS 的动作面板、锚定菜单、确认框、筛选侧栏及表单。
手机使用底部面板，平板和桌面使用锚定菜单或筛选侧栏。宽屏表单保留左侧来源列表。
实现截图覆盖 C5、C6、C7、D2、D3、D4、D5、F2、F4、F5、F6、F9、F10、F11、F12、G2。
当前验收验证了各断点的布局、边界与主交互。外层 Flutter 导航、分类管理、
图片上传和剩余消息形态仍有设计差异，逐像素验收继续保留为待完成项。

## 验收

P0 完成时本目录应满足：

- [ ] 68 个 `<sid>.json` 全部存在，每个含 4 主题 × 3 断点
- [ ] 截图 68 × 4 ×（手机全量 + 相关屏的平板/桌面）齐备
- [ ] 所有 `rect` 与截图逐屏抽查一致（抽 10 屏核对）
- [ ] `docs/design-tokens-map.md` 的四主题取值与 JSON 中同名 token 完全一致
