import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

/// 一套主题的样式令牌。数值取自设计稿 tokens.css 的四套主题块，
/// 已从 oklch 换算为 sRGB。换算按 CSS Color 4 的 oklch → sRGB 公式，
/// 与设计稿在浏览器里的渲染一致。
class LingPalette {
  const LingPalette({
    required this.theme,
    required this.background,
    required this.surface,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.tertiary,
    required this.scrim,
    required this.cardRadius,
    required this.chipRadius,
    required this.displayFont,
    required this.bodyFont,
    required this.numberFont,
    required this.numberWeight,
    required this.displayWeight,
    required this.displayTracking,
    required this.coverTexture,
    required this.emotionVeil,
    required this.elevation,
    required this.emotion,
  });

  final core.Theme theme;
  final Color background;
  final Color surface;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondary;
  final Color tertiary;
  final Color scrim;

  /// 卡片圆角。色域主题强制直角，是这套主题的识别点。
  final double cardRadius;
  final double chipRadius;

  final String displayFont;
  final String bodyFont;
  final String numberFont;
  final FontWeight numberWeight;
  final FontWeight displayWeight;
  final double displayTracking;
  final double coverTexture;

  /// 封面情绪蒙层不透明度（需求 5.2）。纸月历与星图 15%，色域 45%，磨砂玻璃 30%。
  final double emotionVeil;

  /// 卡片投影。无消息日卡片不使用投影，层次差异来自投影的有无（需求 4.4）。
  final List<BoxShadow> elevation;

  /// 6 个情绪色系的鲜艳档。色相序列在 4 套主题下保持一致，
  /// 明度与饱和度按主题调整（需求 12.2）。
  final Map<core.EmotionColorFamily, Color> emotion;

  /// 设计稿的 8pt 基线和三档窗口断点。
  static const double spaceUnit = 8;
  static const double phoneWidth = 390;
  static const double tabletWidth = 834;
  static const double desktopWidth = 1280;
  static const double phoneHeight = 844;
  static const double tabletHeight = 1112;
  static const double desktopHeight = 800;

  double space(double multiplier) => spaceUnit * multiplier;

  bool get isColorField => theme == core.Theme.COLOR_FIELD;
  bool get isFrostedGlass => theme == core.Theme.FROSTED_GLASS;

  /// 中性灰，用于待评估与无情绪类型的日期。
  Color get emotionNeutral => emotionNeutralOf(theme);

  static Color emotionNeutralOf(core.Theme theme) => switch (theme) {
    core.Theme.PAPER_CALENDAR => const Color(0xFFDDD9D4),
    core.Theme.STAR_MAP => const Color(0xFF3D4254),
    core.Theme.COLOR_FIELD => const Color(0xFFE2E2E2),
    core.Theme.FROSTED_GLASS => const Color(0x24FFFFFF),
  };

  Color emotionColor(core.EmotionColorFamily? family) =>
      family == null ? emotionNeutral : emotion[family]!;

  Color get navBackground => isFrostedGlass ? const Color(0x1CFFFFFF) : surface;
  Color get navIndicator =>
      isFrostedGlass ? const Color(0x4DFFFFFF) : primaryContainer;
  Color get pageBackground => isFrostedGlass ? Colors.transparent : background;
  Color get highlightCard => isFrostedGlass ? const Color(0x21FFFFFF) : surface;
  Color get highlightBorder =>
      isFrostedGlass ? const Color(0x47FFFFFF) : outline;
  Color get selectedChip => isFrostedGlass ? const Color(0xE6FFFFFF) : primary;
  Color get chipSurface => isFrostedGlass ? const Color(0x6B070D19) : surface;
  Color get coverLevelSurface =>
      isFrostedGlass ? const Color(0x9EFFFFFF) : surface;
  Color get coverLevelInk =>
      isFrostedGlass ? const Color(0xFF1E293D) : onSurface;
  Color get coverShade =>
      isFrostedGlass ? const Color(0x4D11161F) : Colors.transparent;
  List<BoxShadow> get elevation2 =>
      isColorField ? [const BoxShadow(offset: Offset(3, 3))] : elevation;
  List<BoxShadow> get elevation3 =>
      isColorField ? [const BoxShadow(offset: Offset(6, 6))] : elevation;
}

/// Flutter 侧使用的主题标识，保留与核心规则引擎的枚举一一对应关系。
enum LingThemeKind {
  PAPER_CALENDAR,
  STAR_MAP,
  COLOR_FIELD,
  FROSTED_GLASS;

  core.Theme get coreTheme => switch (this) {
    LingThemeKind.PAPER_CALENDAR => core.Theme.PAPER_CALENDAR,
    LingThemeKind.STAR_MAP => core.Theme.STAR_MAP,
    LingThemeKind.COLOR_FIELD => core.Theme.COLOR_FIELD,
    LingThemeKind.FROSTED_GLASS => core.Theme.FROSTED_GLASS,
  };

  static LingThemeKind fromCore(core.Theme theme) => switch (theme) {
    core.Theme.PAPER_CALENDAR => LingThemeKind.PAPER_CALENDAR,
    core.Theme.STAR_MAP => LingThemeKind.STAR_MAP,
    core.Theme.COLOR_FIELD => LingThemeKind.COLOR_FIELD,
    core.Theme.FROSTED_GLASS => LingThemeKind.FROSTED_GLASS,
  };
}

const String kNumberFont = 'Archivo';
const String kSerifFont = 'Noto Serif SC';
const String kSansFont = 'Noto Sans SC';

/// 纸月历：暖白纸底 + 墨黑 + 单点朱红。
const LingPalette paperCalendar = LingPalette(
  theme: core.Theme.PAPER_CALENDAR,
  background: Color(0xFFF6F2EA),
  surface: Color(0xFFFBF8F3),
  surfaceContainerLow: Color(0xFFF0EBE2),
  surfaceContainer: Color(0xFFE9E3D8),
  surfaceContainerHigh: Color(0xFFE0D8CB),
  onSurface: Color(0xFF3C3228),
  onSurfaceVariant: Color(0xFF75685A),
  outline: Color(0xFFCFC4B4),
  outlineVariant: Color(0xFFE0D8CD),
  primary: Color(0xFFB23A2E),
  onPrimary: Color(0xFFFFF8F4),
  primaryContainer: Color(0xFFF3D2C4),
  onPrimaryContainer: Color(0xFF7A2418),
  secondary: Color(0xFF3E5870),
  tertiary: Color(0xFF4E8A5E),
  scrim: Color(0x6B3C3228),
  cardRadius: 18,
  chipRadius: 999,
  displayFont: kSerifFont,
  bodyFont: kSansFont,
  numberFont: kNumberFont,
  numberWeight: FontWeight.w800,
  displayWeight: FontWeight.w700,
  displayTracking: -0.01,
  coverTexture: .55,
  emotionVeil: 0.15,
  elevation: [BoxShadow(color: Color(0xFFE0D8CD), offset: Offset(0, 1))],
  emotion: {
    core.EmotionColorFamily.WARM_YELLOW: Color(0xFFF6C453),
    core.EmotionColorFamily.PINK: Color(0xFFF0A3B5),
    core.EmotionColorFamily.LIGHT_GREEN: Color(0xFFB7D9A8),
    core.EmotionColorFamily.LIGHT_BLUE: Color(0xFFA9C7E6),
    core.EmotionColorFamily.ORANGE_RED: Color(0xFFE07A3D),
    core.EmotionColorFamily.GRAY_BROWN: Color(0xFFC4B6A4),
  },
);

/// 星图：深靛底 + 黄铜。饱和度压低，靠明度拉层次。
const LingPalette starMap = LingPalette(
  theme: core.Theme.STAR_MAP,
  background: Color(0xFF1C2033),
  surface: Color(0xFF252A40),
  surfaceContainerLow: Color(0xFF2C324B),
  surfaceContainer: Color(0xFF363D58),
  surfaceContainerHigh: Color(0xFF434A67),
  onSurface: Color(0xFFF3EFE6),
  onSurfaceVariant: Color(0xFFC2B9A8),
  outline: Color(0xFF5A6178),
  outlineVariant: Color(0xFF3E455C),
  primary: Color(0xFFE6C36A),
  onPrimary: Color(0xFF3A2E14),
  primaryContainer: Color(0xFF5C4A28),
  onPrimaryContainer: Color(0xFFF6E2A8),
  secondary: Color(0xFFA9C6D4),
  tertiary: Color(0xFFA8D4BE),
  scrim: Color(0xA8141826),
  cardRadius: 18,
  chipRadius: 6,
  displayFont: kSerifFont,
  bodyFont: kSansFont,
  numberFont: kNumberFont,
  numberWeight: FontWeight.w500,
  displayWeight: FontWeight.w600,
  displayTracking: .01,
  coverTexture: .55,
  emotionVeil: 0.15,
  elevation: [
    BoxShadow(color: Color(0x80121622), blurRadius: 14, offset: Offset(0, 4)),
  ],
  emotion: {
    core.EmotionColorFamily.WARM_YELLOW: Color(0xFFF2D06A),
    core.EmotionColorFamily.PINK: Color(0xFFE8A3B0),
    core.EmotionColorFamily.LIGHT_GREEN: Color(0xFFB4D9B0),
    core.EmotionColorFamily.LIGHT_BLUE: Color(0xFFA4C4E0),
    core.EmotionColorFamily.ORANGE_RED: Color(0xFFE08A4A),
    core.EmotionColorFamily.GRAY_BROWN: Color(0xFFB0A496),
  },
);

/// 色域：近白无彩底，硬边直角，色彩预算让给情绪色块。
const LingPalette colorField = LingPalette(
  theme: core.Theme.COLOR_FIELD,
  background: Color(0xFFF8F8F8),
  surface: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF4F4F4),
  surfaceContainer: Color(0xFFEBEBEB),
  surfaceContainerHigh: Color(0xFFDFDFDF),
  onSurface: Color(0xFF1A1A1A),
  onSurfaceVariant: Color(0xFF5C5C5C),
  outline: Color(0xFF1A1A1A),
  outlineVariant: Color(0xFFBDBDBD),
  primary: Color(0xFF1A1A1A),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFFFD24D),
  onPrimaryContainer: Color(0xFF1A1A1A),
  secondary: Color(0xFF3A5FD0),
  tertiary: Color(0xFF3E9A5A),
  scrim: Color(0x801A1A1A),
  cardRadius: 0,
  chipRadius: 0,
  displayFont: kNumberFont,
  bodyFont: kSansFont,
  numberFont: kNumberFont,
  numberWeight: FontWeight.w800,
  displayWeight: FontWeight.w800,
  displayTracking: -0.025,
  coverTexture: .55,
  emotionVeil: 0.45,
  elevation: [BoxShadow(color: Color(0xFF1A1A1A), offset: Offset(3, 3))],
  emotion: {
    core.EmotionColorFamily.WARM_YELLOW: Color(0xFFFFD24D),
    core.EmotionColorFamily.PINK: Color(0xFFE87890),
    core.EmotionColorFamily.LIGHT_GREEN: Color(0xFFA8E070),
    core.EmotionColorFamily.LIGHT_BLUE: Color(0xFF7EB4F0),
    core.EmotionColorFamily.ORANGE_RED: Color(0xFFE85A28),
    core.EmotionColorFamily.GRAY_BROWN: Color(0xFFB8A898),
  },
);

/// 磨砂玻璃：深色材质配白色文字。Flutter Web 不做逐卡 backdrop-filter，
/// 用半透明深色底模拟材质厚度，避免一屏几十张卡片的离屏合成。
const LingPalette frostedGlass = LingPalette(
  theme: core.Theme.FROSTED_GLASS,
  background: Color(0xFF09152C),
  surface: Color(0x66070D19),
  surfaceContainerLow: Color(0x47070D19),
  surfaceContainer: Color(0x85070D19),
  surfaceContainerHigh: Color(0x9E070D19),
  onSurface: Color(0xF5FFFFFF),
  onSurfaceVariant: Color(0xB8FFFFFF),
  outline: Color(0x42FFFFFF),
  outlineVariant: Color(0x24FFFFFF),
  primary: Color(0xEBFFFFFF),
  onPrimary: Color(0xFF2A3144),
  primaryContainer: Color(0x42FFFFFF),
  onPrimaryContainer: Color(0xF7FFFFFF),
  secondary: Color(0xFF8EC8F0),
  tertiary: Color(0xFF8EE0B8),
  scrim: Color(0x47060D1A),
  cardRadius: 18,
  chipRadius: 999,
  displayFont: kSansFont,
  bodyFont: kSansFont,
  numberFont: kNumberFont,
  numberWeight: FontWeight.w600,
  displayWeight: FontWeight.w600,
  displayTracking: -0.022,
  coverTexture: .55,
  emotionVeil: 0.30,
  elevation: [
    BoxShadow(color: Color(0x40141A28), blurRadius: 26, offset: Offset(0, 8)),
  ],
  emotion: {
    core.EmotionColorFamily.WARM_YELLOW: Color(0xFFF6D878),
    core.EmotionColorFamily.PINK: Color(0xFFF0B0BE),
    core.EmotionColorFamily.LIGHT_GREEN: Color(0xFFC4E8B0),
    core.EmotionColorFamily.LIGHT_BLUE: Color(0xFFB4D0F0),
    core.EmotionColorFamily.ORANGE_RED: Color(0xFFF0A060),
    core.EmotionColorFamily.GRAY_BROWN: Color(0xFFD0C4B4),
  },
);

const Map<core.Theme, LingPalette> kPalettes = {
  core.Theme.PAPER_CALENDAR: paperCalendar,
  core.Theme.STAR_MAP: starMap,
  core.Theme.COLOR_FIELD: colorField,
  core.Theme.FROSTED_GLASS: frostedGlass,
};

/// 主题扩展，组件从这里取令牌，不直接引用调色板常量。
class LingTheme extends ThemeExtension<LingTheme> {
  const LingTheme(this.palette);

  final LingPalette palette;

  static LingTheme of(BuildContext context) =>
      Theme.of(context).extension<LingTheme>() ??
      const LingTheme(paperCalendar);

  @override
  LingTheme copyWith({LingPalette? palette}) =>
      LingTheme(palette ?? this.palette);

  @override
  LingTheme lerp(ThemeExtension<LingTheme>? other, double t) =>
      other is LingTheme && t >= 0.5 ? other : this;
}

ThemeData lingThemeData(core.Theme theme) {
  final palette = kPalettes[theme]!;
  final scheme = ColorScheme(
    brightness:
        theme == core.Theme.PAPER_CALENDAR || theme == core.Theme.COLOR_FIELD
        ? Brightness.light
        : Brightness.dark,
    primary: palette.primary,
    onPrimary: palette.onPrimary,
    primaryContainer: palette.primaryContainer,
    onPrimaryContainer: palette.onPrimaryContainer,
    secondary: palette.secondary,
    onSecondary: palette.onPrimary,
    secondaryContainer: palette.surfaceContainer,
    onSecondaryContainer: palette.onSurface,
    tertiary: palette.tertiary,
    onTertiary: palette.onPrimary,
    tertiaryContainer: palette.surfaceContainer,
    onTertiaryContainer: palette.onSurface,
    error: const Color(0xFFB3261E),
    onError: const Color(0xFFFFFFFF),
    errorContainer: const Color(0xFFF9DEDC),
    onErrorContainer: const Color(0xFF410E0B),
    surface: palette.surface,
    onSurface: palette.onSurface,
    surfaceContainerLowest: palette.background,
    surfaceContainerLow: palette.surfaceContainerLow,
    surfaceContainer: palette.surfaceContainer,
    surfaceContainerHigh: palette.surfaceContainerHigh,
    surfaceContainerHighest: palette.surfaceContainerHigh,
    onSurfaceVariant: palette.onSurfaceVariant,
    outline: palette.outline,
    outlineVariant: palette.outlineVariant,
    scrim: palette.scrim,
    shadow: const Color(0xFF000000),
    inverseSurface: palette.onSurface,
    onInverseSurface: palette.surface,
    inversePrimary: palette.primaryContainer,
  );
  final base =
      theme == core.Theme.PAPER_CALENDAR || theme == core.Theme.COLOR_FIELD
      ? ThemeData.light()
      : ThemeData.dark();
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.pageBackground,
    extensions: [LingTheme(palette)],
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        side: BorderSide(color: palette.outlineVariant),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        borderSide: BorderSide(color: palette.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        borderSide: BorderSide(color: palette.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        borderSide: BorderSide(color: palette.primary, width: 2),
      ),
    ),
    textTheme: base.textTheme
        .apply(
          fontFamily: palette.bodyFont,
          fontFamilyFallback: const [kSansFont],
          bodyColor: palette.onSurface,
          displayColor: palette.onSurface,
        )
        .copyWith(
          displayLarge: base.textTheme.displayLarge?.copyWith(
            fontFamily: palette.displayFont,
            fontFamilyFallback: const [kSansFont],
            fontWeight: palette.displayWeight,
            letterSpacing: palette.displayTracking,
          ),
          displayMedium: base.textTheme.displayMedium?.copyWith(
            fontFamily: palette.displayFont,
            fontFamilyFallback: const [kSansFont],
            fontWeight: palette.displayWeight,
            letterSpacing: palette.displayTracking,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontFamily: palette.displayFont,
            fontFamilyFallback: const [kSansFont],
            fontWeight: palette.displayWeight,
            letterSpacing: palette.displayTracking,
          ),
        ),
  );
}
