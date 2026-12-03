import 'dart:math' as math;

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';

/// 关系天气图标。形状按天气类型区分，不依赖颜色传达含义。
class WeatherIcon extends StatelessWidget {
  const WeatherIcon(
    this.weather, {
    super.key,
    this.size = 18,
    this.color,
    this.tooltip,
  });

  final core.WeatherType weather;
  final double size;
  final Color? color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Tooltip(
      message: tooltip ?? weatherLabel(weather),
      child: SizedBox(
        key: ValueKey('weather-${weather.name}'),
        width: size,
        height: size,
        child: CustomPaint(
          painter: _WeatherPainter(weather, color ?? palette.onSurface),
        ),
      ),
    );
  }
}

/// 天气的中文名，用于无障碍提示与摘要行。
String weatherLabel(core.WeatherType weather) => switch (weather) {
  core.WeatherType.RAINBOW => '彩虹',
  core.WeatherType.SUNNY => '晴',
  core.WeatherType.PARTLY_CLOUDY => '多云',
  core.WeatherType.CLOUDY => '阴',
  core.WeatherType.WINDY => '大风',
  core.WeatherType.LIGHT_RAIN => '小雨',
  core.WeatherType.RAIN => '中雨',
  core.WeatherType.HEAVY_RAIN => '大雨',
  core.WeatherType.THUNDERSTORM => '雷阵雨',
  core.WeatherType.SNOW => '雪',
  core.WeatherType.FOG => '雾',
  core.WeatherType.PENDING => '待评估',
};

class _WeatherPainter extends CustomPainter {
  _WeatherPainter(this.weather, this.ink);

  final core.WeatherType weather;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = ink
      ..style = PaintingStyle.fill;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.28;

    switch (weather) {
      case core.WeatherType.SUNNY:
        canvas.drawCircle(center, radius, paint);
        _rays(canvas, center, size.width * 0.42, size.width * 0.5, paint, 8);
      case core.WeatherType.PARTLY_CLOUDY:
        canvas.drawCircle(
          Offset(size.width * 0.38, size.height * 0.34),
          radius * 0.7,
          paint,
        );
        _cloud(canvas, size, fill, 0.62);
      case core.WeatherType.CLOUDY:
        _cloud(canvas, size, fill, 0.5);
      case core.WeatherType.WINDY:
        for (final y in [0.32, 0.5, 0.68]) {
          canvas.drawLine(
            Offset(size.width * 0.12, size.height * y),
            Offset(size.width * (y == 0.5 ? 0.88 : 0.72), size.height * y),
            paint,
          );
        }
      case core.WeatherType.LIGHT_RAIN:
      case core.WeatherType.RAIN:
      case core.WeatherType.HEAVY_RAIN:
        _cloud(canvas, size, fill, 0.36);
        _drops(
          canvas,
          size,
          paint,
          weather == core.WeatherType.LIGHT_RAIN
              ? 2
              : weather == core.WeatherType.RAIN
              ? 3
              : 4,
        );
      case core.WeatherType.THUNDERSTORM:
        _cloud(canvas, size, fill, 0.32);
        final bolt = Path()
          ..moveTo(size.width * 0.56, size.height * 0.46)
          ..lineTo(size.width * 0.42, size.height * 0.68)
          ..lineTo(size.width * 0.54, size.height * 0.68)
          ..lineTo(size.width * 0.4, size.height * 0.9);
        canvas.drawPath(bolt, paint);
      case core.WeatherType.SNOW:
        _rays(canvas, center, size.width * 0.16, size.width * 0.46, paint, 6);
        canvas.drawCircle(center, size.width * 0.06, fill);
      case core.WeatherType.FOG:
        for (final y in [0.3, 0.46, 0.62, 0.78]) {
          canvas.drawLine(
            Offset(size.width * 0.14, size.height * y),
            Offset(size.width * 0.86, size.height * y),
            paint..strokeWidth = size.width * 0.07,
          );
        }
      case core.WeatherType.RAINBOW:
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(center.dx, size.height * 0.72),
              width: size.width * (0.9 - i * 0.22),
              height: size.height * (0.9 - i * 0.22),
            ),
            3.1416,
            3.1416,
            false,
            paint,
          );
        }
      case core.WeatherType.PENDING:
        canvas.drawCircle(center, radius, paint);
        canvas.drawLine(
          Offset(center.dx, center.dy - radius * 0.45),
          Offset(center.dx, center.dy + radius * 0.15),
          paint,
        );
        canvas.drawCircle(
          Offset(center.dx, center.dy + radius * 0.5),
          size.width * 0.045,
          fill,
        );
    }
  }

  void _cloud(Canvas canvas, Size size, Paint fill, double top) {
    final path = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width * 0.38, size.height * (top + 0.12)),
          radius: size.width * 0.16,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width * 0.56, size.height * top),
          radius: size.width * 0.2,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width * 0.72, size.height * (top + 0.14)),
          radius: size.width * 0.14,
        ),
      )
      ..addRect(
        Rect.fromLTWH(
          size.width * 0.26,
          size.height * (top + 0.14),
          size.width * 0.52,
          size.height * 0.16,
        ),
      );
    canvas.drawPath(path, fill);
  }

  void _drops(Canvas canvas, Size size, Paint paint, int count) {
    for (var i = 0; i < count; i++) {
      final x = size.width * (0.28 + i * (0.44 / (count - 1).clamp(1, 4)));
      canvas.drawLine(
        Offset(x, size.height * 0.66),
        Offset(x - size.width * 0.06, size.height * 0.86),
        paint,
      );
    }
  }

  void _rays(
    Canvas canvas,
    Offset center,
    double inner,
    double outer,
    Paint paint,
    int count,
  ) {
    for (var i = 0; i < count; i++) {
      final angle = i * 6.2832 / count;
      canvas.drawLine(
        center + Offset(inner * math.cos(angle), inner * math.sin(angle)),
        center + Offset(outer * math.cos(angle), outer * math.sin(angle)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WeatherPainter old) =>
      old.weather != weather || old.ink != ink;
}

/// 情绪色点。色相由情绪类型决定，待评估时不绘制（需求 4.6）。
class EmotionDot extends StatelessWidget {
  const EmotionDot({super.key, required this.family, this.size = 10});

  final core.EmotionColorFamily? family;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Container(
      key: const ValueKey('emotion-dot'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.emotionColor(family),
        shape: BoxShape.circle,
        border: Border.all(color: palette.outlineVariant),
      ),
    );
  }
}

/// 角标：高光、收藏、小本本、待重评。形状不同，不靠颜色区分。
class MarkBadge extends StatelessWidget {
  const MarkBadge(this.kind, {super.key});

  final MarkKind kind;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final highlight = kind == MarkKind.highlight;
    return Tooltip(
      message: kind.label,
      child: Container(
        key: ValueKey('mark-${kind.name}'),
        width: 18,
        height: 18,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: highlight ? palette.primary : palette.surface,
          shape: BoxShape.circle,
          boxShadow: palette.elevation,
        ),
        child: Icon(
          kind.icon,
          size: 11,
          color: highlight ? palette.onPrimary : palette.onSurfaceVariant,
        ),
      ),
    );
  }
}

enum MarkKind {
  highlight('高光'),
  favorite('收藏'),
  note('小本本'),
  stale('待重评');

  const MarkKind(this.label);
  final String label;

  IconData get icon => switch (this) {
    MarkKind.highlight => Icons.star,
    MarkKind.favorite => Icons.bookmark_border,
    MarkKind.note => Icons.sticky_note_2_outlined,
    MarkKind.stale => Icons.refresh,
  };
}

/// 进入日详情的箭头按钮。与卡片主体分开，是进入日详情的唯一入口。
class DetailArrow extends StatelessWidget {
  const DetailArrow({
    super.key,
    required this.onPressed,
    required this.tooltip,
  });

  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Tooltip(
      message: tooltip,
      child: Material(
        key: const ValueKey('detail-arrow'),
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                key: const ValueKey('detail-arrow-disc'),
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.surface.withValues(alpha: .82),
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.outlineVariant, width: .8),
                ),
                child: const Icon(Icons.arrow_forward, size: 15),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
