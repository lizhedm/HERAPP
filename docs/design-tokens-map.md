# 设计 token 映射表（P0 产物骨架）

本文件由 `LingLing-design-preview/styles/tokens.css` 自动抽取生成，是 P0 批次的起点。
P0 必须做三件事：**校验下表 → 精确换算 oklch → 落到 Dart 常量/ThemeExtension 并回填右列**。

## 规则

1. 每行 = 一个 token。四套主题全部必须实现，`（继承 :root）` 表示该主题未覆写、沿用根值。
2. `oklch(...)` 不能直接用于 Flutter `Color`，需按 OKLab → linear sRGB → gamma 精确换算成 hex；
   带 alpha（`/ .40`）与变量嵌套（`oklch(var(--mat-tint) / .52)`）的先合成再换算。
3. 原 `oklch` 值必须保留为代码注释，便于将来回归校对。
4. 页面代码禁止出现任何字面色值；一律经 `Theme.of(context).extension<LingTheme>()` 或 token 常量取。
5. `--ui-*` 是预览工作台外壳的配色，**不属于产品 token，已从表中剔除**。
6. 字体族/字重/字距三行（`--font-*`、`--num-weight`、`--display-weight`、`--display-tracking`）
   需映射到 `TextTheme` 与 `GoogleFonts`/assets 字体，不得只在局部 TextStyle 里写。

## oklch → sRGB 参考实现（P0 直接用，不要目测取色）

```python
import math
def oklch_to_hex(L, C, H, alpha=1.0):
    h = math.radians(H); a = C*math.cos(h); b = C*math.sin(h)
    l_ = L + 0.3963377774*a + 0.2158037573*b
    m_ = L - 0.1055613458*a - 0.0638541728*b
    s_ = L - 0.0894841775*a - 1.2914855480*b
    l, m, s = l_**3, m_**3, s_**3
    r =  4.0767416621*l - 3.3077115913*m + 0.2309699292*s
    g = -1.2684380046*l + 2.6097574011*m - 0.3413193965*s
    bb= -0.0041960863*l - 0.7034186147*m + 1.7076147010*s
    def enc(x):
        x = 0.0 if x < 0 else 1.0 if x > 1 else x
        return 12.92*x if x <= 0.0031308 else 1.055*x**(1/2.4)-0.055
    r,g,bb = (round(enc(v)*255) for v in (r,g,bb))
    return f"#{(r<<16|g<<8|bb):06X}{'' if alpha>=1 else format(round(alpha*255),'02X')}"
# 例：oklch(46% .145 28) → oklch_to_hex(.46,.145,28)
```

## 映射表

| CSS 变量 | Dart 字段（建议） | 源值 | PAPER_CALENDAR | STAR_MAP | COLOR_FIELD | FROSTED_GLASS |
| --- | --- | --- | --- | --- | --- | --- |
| `--u` | `spaceUnit` | 8px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--r-card` | `cardRadius` | 18px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--texture` | `coverTexture` | .55 | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--emo-veil` | `emotionVeil` | .15 | `.15` | `.15` | `.45` | `.30` |
| `--w-phone` | `phoneWidth` | 390px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--h-phone` | `phoneHeight` | 844px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--w-tablet` | `tabletWidth` | 834px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--h-tablet` | `tabletHeight` | 1112px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--w-desktop` | `desktopWidth` | 1280px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--h-desktop` | `desktopHeight` | 800px | （继承 :root） | （继承 :root） | （继承 :root） | （继承 :root） |
| `--font-display` | `fontDisplay` | "Noto Serif SC", serif | `"Noto Serif SC", serif` | `"Noto Serif SC", serif` | `"Archivo", "Noto Sans SC", sans-serif` | `"SF Pro Display", -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif` |
| `--font-body` | `fontBody` | "Noto Sans SC", sans-serif | `"Noto Sans SC", sans-serif` | `"Noto Sans SC", sans-serif` | `"Noto Sans SC", sans-serif` | `"SF Pro Text", -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif` |
| `--font-num` | `fontNum` | "Archivo", "IBM Plex Mono", monospace | `"Archivo", "IBM Plex Mono", monospace` | `"Archivo", monospace` | `"Archivo", monospace` | `"SF Pro Display", -apple-system, "Archivo", sans-serif` |
| `--num-weight` | `numWeight` | 800 | `800` | `500` | `800` | `600` |
| `--display-weight` | `displayWeight` | 700 | `700` | `600` | `800` | `600` |
| `--display-tracking` | `displayTracking` | -0.01em | `-0.01em` | `.01em` | `-0.025em` | `-0.022em` |
| `--bg` | `bg` | oklch(96.5% .012 85) | `oklch(96.5% .012 85)` | `oklch(19% .035 265)` | `oklch(97.6% 0 0)` | `radial-gradient(118% 82% at 12% 4%, var(--wp-1, oklch(44% .12 28)) 0%, transparent 56%), radial-gradient(11…` |
| `--surface` | `surface` | oklch(98.4% .008 85) | `oklch(98.4% .008 85)` | `oklch(23% .038 265)` | `oklch(100% 0 0)` | `oklch(var(--mat-tint) / .40)` |
| `--surf-c-low` | `surfaceContainerLow` | oklch(94.6% .014 85) | `oklch(94.6% .014 85)` | `oklch(26% .04 264)` | `oklch(96% 0 0)` | `oklch(var(--mat-tint) / .28)` |
| `--surf-c` | `surfaceContainer` | oklch(92.2% .016 82) | `oklch(92.2% .016 82)` | `oklch(30% .042 263)` | `oklch(93.4% 0 0)` | `oklch(var(--mat-tint) / .52)` |
| `--surf-c-high` | `surfaceContainerHigh` | oklch(89% .02 80) | `oklch(89% .02 80)` | `oklch(35% .045 262)` | `oklch(89.5% 0 0)` | `oklch(var(--mat-tint) / .62)` |
| `--on-surface` | `onSurface` | oklch(23% .018 60) | `oklch(23% .018 60)` | `oklch(94% .014 80)` | `oklch(16% 0 0)` | `oklch(100% 0 0 / .96)` |
| `--on-surface-var` | `onSurfaceVariant` | oklch(46% .016 62) | `oklch(46% .016 62)` | `oklch(74% .02 78)` | `oklch(42% 0 0)` | `oklch(100% 0 0 / .72)` |
| `--outline` | `outline` | oklch(80% .016 72) | `oklch(80% .016 72)` | `oklch(45% .035 262)` | `oklch(16% 0 0)` | `oklch(100% 0 0 / .26)` |
| `--outline-var` | `outlineVariant` | oklch(87% .012 76) | `oklch(87% .012 76)` | `oklch(34% .032 263)` | `oklch(78% 0 0)` | `oklch(100% 0 0 / .14)` |
| `--primary` | `primary` | oklch(46% .145 28) | `oklch(46% .145 28)` | `oklch(82% .115 84)` | `oklch(16% 0 0)` | `oklch(100% 0 0 / .92)` |
| `--on-primary` | `onPrimary` | oklch(98% .01 60) | `oklch(98% .01 60)` | `oklch(22% .05 70)` | `oklch(100% 0 0)` | `oklch(28% .04 262)` |
| `--primary-con` | `primaryContainer` | oklch(91% .05 38) | `oklch(91% .05 38)` | `oklch(34% .07 80)` | `oklch(88% .17 95)` | `oklch(100% 0 0 / .26)` |
| `--on-primary-con` | `onPrimaryContainer` | oklch(30% .12 28) | `oklch(30% .12 28)` | `oklch(90% .09 84)` | `oklch(16% 0 0)` | `oklch(100% 0 0 / .97)` |
| `--secondary` | `secondary` | oklch(42% .05 230) | `oklch(42% .05 230)` | `oklch(76% .07 215)` | `oklch(52% .2 258)` | `oklch(84% .13 232)` |
| `--tertiary` | `tertiary` | oklch(52% .09 150) | `oklch(52% .09 150)` | `oklch(78% .08 160)` | `oklch(58% .17 150)` | `oklch(86% .14 155)` |
| `--elev-1` | `elevation1` | 0 1px 0 var(--outline-var) | `0 1px 0 var(--outline-var)` | `0 1px 2px oklch(12% .03 265 / .5)` | `none` | `0 1px 2px oklch(18% .03 262 / .16)` |
| `--elev-2` | `elevation2` | 0 2px 0 var(--outline-var), 0 0 0 1px var(--outline-var) | `0 2px 0 var(--outline-var), 0 0 0 1px var(--outline-var)` | `0 4px 14px oklch(12% .03 265 / .55)` | `3px 3px 0 var(--outline)` | `0 8px 26px oklch(16% .03 262 / .26)` |
| `--elev-3` | `elevation3` | 4px 4px 0 var(--surf-c-high) | `4px 4px 0 var(--surf-c-high)` | `0 10px 34px oklch(10% .03 265 / .62)` | `6px 6px 0 var(--outline)` | `0 22px 60px oklch(14% .03 262 / .36)` |
| `--card-border` | `cardBorder` | 1px solid var(--outline) | `1px solid var(--outline)` | `1px solid var(--outline-var)` | `1.5px solid var(--outline)` | `1px solid var(--outline-var)` |
| `--nav-bg` | `navBackground` | var(--surface) | `var(--surface)` | `oklch(21% .036 265)` | `var(--surface)` | `oklch(100% 0 0 / .11)` |
| `--nav-ind` | `navIndicator` | var(--primary-con) | `var(--primary-con)` | `var(--primary-con)` | `var(--primary-con)` | `oklch(100% 0 0 / .3)` |
| `--chip-radius` | `chipRadius` | 999px | `999px` | `6px` | `0px` | `999px` |
| `--scrim` | `scrim` | oklch(23% .018 60 / .42) | `oklch(23% .018 60 / .42)` | `oklch(12% .03 265 / .66)` | `oklch(16% 0 0 / .5)` | `oklch(16% .03 262 / .28)` |
| `--emo-warm` | `emotionWarm` | oklch(84% .155 88) | `oklch(84% .155 88)` | `oklch(86% .13 90)` | `oklch(86% .18 92)` | `oklch(88% .14 92)` |
| `--emo-pink` | `emotionPink` | oklch(81% .12 15) | `oklch(81% .12 15)` | `oklch(80% .105 10)` | `oklch(74% .16 8)` | `oklch(84% .12 12)` |
| `--emo-green` | `emotionGreen` | oklch(85% .10 150) | `oklch(85% .10 150)` | `oklch(82% .095 155)` | `oklch(84% .15 148)` | `oklch(87% .11 152)` |
| `--emo-blue` | `emotionBlue` | oklch(82% .085 240) | `oklch(82% .085 240)` | `oklch(79% .085 240)` | `oklch(76% .13 245)` | `oklch(84% .10 240)` |
| `--emo-orange` | `emotionOrange` | oklch(72% .17 40) | `oklch(72% .17 40)` | `oklch(74% .15 45)` | `oklch(66% .21 38)` | `oklch(78% .16 42)` |
| `--emo-ash` | `emotionAsh` | oklch(76% .035 70) | `oklch(76% .035 70)` | `oklch(68% .025 70)` | `oklch(70% .04 70)` | `oklch(80% .03 70)` |
| `--emo-none` | `emotionNone` | oklch(88% .006 85) | `oklch(88% .006 85)` | `oklch(38% .02 265)` | `oklch(91% 0 0)` | `oklch(100% 0 0 / .14)` |
| `--r-card-mult` | `cardRadiusMultiplier` | 0 | — | — | `0` | — |
| `--mat-tint` | `materialTint` | 16% .028 262 | — | — | — | `16% .028 262` |
| `--mat-ultrathin` | `materialUltraThin` | saturate(180%) blur(14px) | — | — | — | `saturate(180%) blur(14px)` |
| `--mat-thin` | `materialThin` | saturate(180%) blur(22px) | — | — | — | `saturate(180%) blur(22px)` |
| `--mat-regular` | `materialRegular` | saturate(190%) blur(34px) | — | — | — | `saturate(190%) blur(34px)` |
| `--mat-thick` | `materialThick` | saturate(200%) blur(54px) | — | — | — | `saturate(200%) blur(54px)` |

## 情绪色与封面

- `--emo-*` 是 6 个情绪色系 × 各主题，同一角色的封面/日历/图例必须同源，禁止各自取色。
- 封面情绪蒙层不透明度 `--emo-veil` 各主题不同（纸月历 .15 / 星图 .15 / 色域 .45 / 磨砂 .30），
  这是需求 5.2 的规则值，不许在页面里写死。
- 封面等级、天气图标、情绪映射规则**不随主题变化**（见 tokens.css 头部注释），不要跟主题联动。

## Flutter 字体

- `--font-body` 使用 Noto Sans SC 界面字形子集。
- `--font-display` 按主题使用 Noto Serif SC 子集、Archivo 或 Noto Sans SC。缺少对应字形时回退到 Noto Sans SC，再由 Flutter 引擎处理其余字形。
- `--font-num` 使用已有的 Archivo 字重。Noto 子集与 SIL Open Font License 位于 `packages/ling_app/assets/fonts/`。

## 待回填

- [ ] 四主题所有行换算为 hex 并与设计稿截图抽样比对（建议每主题抽 8 个色值）
- [ ] Dart 字段名定稿（如需调整，以上表为基线改一处）
