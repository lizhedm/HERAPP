import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import 'trend_data.dart';

/// 分数曲线。缺分为 null 的点断开，不连线也不补零（需求 9.2）。
/// 画法对齐设计稿 engine.js 的 lineChart：0 到 100 的网格、首条曲线的面积、
/// 高光日用实心点标出。
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.series,
    this.points = const [],
    this.metricLabels = const [],
    this.onPointTap,
    this.height = 210,
  });

  /// 每条曲线一个列表，与横轴对齐。值为 null 表示该位置断开。
  final List<List<int?>> series;
  final List<TrendPoint> points;
  final List<String> metricLabels;
  final ValueChanged<String>? onPointTap;
  final double height;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return SizedBox(
      key: const ValueKey('trend-chart'),
      height: widget.height + 34,
      width: double.infinity,
      child: Column(
        children: [
          SizedBox(
            height: 52,
            child: _selected == null || _selected! >= widget.points.length
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      key: const ValueKey('trend-chart-detail'),
                      color: palette.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                        side: BorderSide(color: palette.outline),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(9, 3, 2, 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.max,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.points[_selected!].label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: palette.onSurfaceVariant,
                                    ),
                                  ),
                                  SingleChildScrollView(
                                    key: const ValueKey('trend-chart-values'),
                                    scrollDirection: Axis.horizontal,
                                    child: Text(
                                      [
                                        for (
                                          var i = 0;
                                          i < widget.series.length;
                                          i++
                                        )
                                          '${i < widget.metricLabels.length ? widget.metricLabels[i] : '指标'} '
                                              '${_selected! < widget.series[i].length ? widget.series[i][_selected!]?.toString() ?? '—' : '—'}',
                                      ].join(' · '),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: palette.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.series.any(
                              (line) =>
                                  _selected! < line.length &&
                                  line[_selected!] != null,
                            ))
                              IconButton(
                                tooltip: '查看对应周期',
                                constraints: const BoxConstraints.tightFor(
                                  width: 32,
                                  height: 32,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () => widget.onPointTap?.call(
                                  widget.points[_selected!].anchor,
                                ),
                                icon: const Icon(Icons.chevron_right, size: 18),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          SizedBox(
            key: const ValueKey('trend-chart-plot'),
            height: widget.height - 52,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (event) {
                  final count = widget.points.length;
                  if (count == 0) return;
                  final fraction =
                      ((event.localPosition.dx - 26) /
                              (constraints.maxWidth - 34))
                          .clamp(0.0, 1.0);
                  setState(() => _selected = (fraction * (count - 1)).round());
                },
                child: CustomPaint(
                  painter: _TrendChartPainter(
                    series: widget.series,
                    labels: [for (final point in widget.points) point.label],
                    selected: _selected,
                    colors: [
                      palette.primary,
                      palette.secondary,
                      palette.tertiary,
                      palette.onSurfaceVariant,
                    ],
                    grid: palette.outlineVariant,
                    axis: palette.onSurfaceVariant,
                    surface: palette.surface,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 34,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < widget.metricLabels.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            color: [
                              palette.primary,
                              palette.secondary,
                              palette.tertiary,
                              palette.onSurfaceVariant,
                            ][i % 4],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            widget.metricLabels[i],
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendChartPainter extends CustomPainter {
  _TrendChartPainter({
    required this.series,
    required this.labels,
    required this.selected,
    required this.colors,
    required this.grid,
    required this.axis,
    required this.surface,
  });

  final List<List<int?>> series;
  final List<String> labels;
  final int? selected;
  final List<Color> colors;
  final Color grid;
  final Color axis;
  final Color surface;

  static const _pad = EdgeInsets.fromLTRB(26, 8, 8, 18);

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTWH(
      _pad.left,
      _pad.top,
      size.width - _pad.horizontal,
      size.height - _pad.vertical,
    );
    final count = series.isEmpty ? 0 : series.first.length;
    if (count == 0 || plot.width <= 0 || plot.height <= 0) return;

    double xOf(int index) => count == 1
        ? plot.center.dx
        : plot.left + index / (count - 1) * plot.width;
    final largest = series
        .expand((line) => line)
        .whereType<int>()
        .fold<int>(100, (max, value) => value > max ? value : max);
    final ceiling = largest <= 100 ? 100 : ((largest + 49) ~/ 50) * 50;
    double yOf(num value) => plot.bottom - (value / ceiling) * plot.height;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final step in [0, 1, 2, 3, 4]) {
      final mark = ceiling * step ~/ 4;
      final y = yOf(mark);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      _label(canvas, '$mark', Offset(plot.left - 5, y), alignRight: true);
    }

    if (selected != null && selected! < count) {
      final x = xOf(selected!);
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = axis.withValues(alpha: .55)
          ..strokeWidth = 1,
      );
    }

    final labelStep = count <= 9 ? 1 : (count / 5).ceil().clamp(1, count);
    for (var index = 0; index < count; index += labelStep) {
      _label(
        canvas,
        index < labels.length ? labels[index] : '${index + 1}',
        Offset(xOf(index), plot.bottom + 10),
        alignCenter: true,
      );
    }
    if ((count - 1) % labelStep != 0) {
      _label(
        canvas,
        count - 1 < labels.length ? labels[count - 1] : '$count',
        Offset(xOf(count - 1), plot.bottom + 10),
        alignRight: true,
      );
    }

    for (var line = 0; line < series.length; line++) {
      final values = series[line];
      final color = colors[line % colors.length];
      final segments = _segments(values);
      for (final segment in segments) {
        if (segment.length < 2) continue;
        final path = Path()
          ..moveTo(xOf(segment.first), yOf(values[segment.first]!));
        for (final index in segment.skip(1)) {
          path.lineTo(xOf(index), yOf(values[index]!));
        }
        if (line == 0) {
          final area = Path.from(path)
            ..lineTo(xOf(segment.last), yOf(0))
            ..lineTo(xOf(segment.first), yOf(0))
            ..close();
          canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.12));
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      for (var index = 0; index < values.length; index++) {
        final value = values[index];
        if (value == null) continue;
        final center = Offset(xOf(index), yOf(value));
        final highlight = value >= 90;
        canvas.drawCircle(
          center,
          highlight ? 4.2 : 2.6,
          Paint()..color = highlight ? color : surface,
        );
        canvas.drawCircle(
          center,
          highlight ? 4.2 : 2.6,
          Paint()
            ..color = highlight ? surface : color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  List<List<int>> _segments(List<int?> values) {
    final segments = <List<int>>[];
    var current = <int>[];
    for (var index = 0; index < values.length; index++) {
      if (values[index] == null) {
        if (current.isNotEmpty) segments.add(current);
        current = [];
      } else {
        current.add(index);
      }
    }
    if (current.isNotEmpty) segments.add(current);
    return segments;
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at, {
    bool alignRight = false,
    bool alignCenter = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: axis, fontSize: 9, fontFamily: 'Archivo'),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        alignRight
            ? at.dx - painter.width
            : alignCenter
            ? at.dx - painter.width / 2
            : at.dx,
        at.dy - painter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _TrendChartPainter oldDelegate) => true;
}

/// 曲线下方的数值行，保留每个点的点击跳转。
class TrendPointList extends StatelessWidget {
  const TrendPointList({super.key, required this.points, required this.onTap});

  final List<TrendPoint> points;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Column(
      children: [
        for (final point in points)
          InkWell(
            key: ValueKey('trend-point-${point.anchor}'),
            onTap: () => onTap(point.anchor),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      point.label,
                      style: TextStyle(
                        color: palette.onSurfaceVariant,
                        fontFamily: palette.numberFont,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      point.value?.toString() ?? '—',
                      style: TextStyle(
                        fontFamily: palette.numberFont,
                        fontWeight: palette.numberWeight,
                        color: palette.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
