import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_components.dart';
import '../design/design_page.dart';
import '../timewall/time_wall_data.dart';
import 'trend_data.dart';

String designTrendFrame(String tabs, String body, {bool empty = false}) =>
    '$tabs${empty ? designHeader('趋势') : ''}$body';

String designTrendChart(
  DesignPage page,
  List<TrendPoint> points,
  List<List<int?>> series,
  List<String> labels,
  ValueChanged<String> onOpen,
) {
  if (points.isEmpty) return '<p class="hint">这个周期还没有分数</p>';
  const width = 560;
  const height = 195;
  final largest = series
      .expand((line) => line)
      .whereType<int>()
      .fold<int>(100, (max, value) => value > max ? value : max);
  final ceiling = largest <= 100 ? 100 : ((largest + 49) ~/ 50) * 50;
  int x(int i) =>
      points.length == 1 ? 288 : 28 + (518 * i / (points.length - 1)).round();
  int y(int v) => 166 - (v.clamp(0, ceiling) * 150 / ceiling).round();
  final chart = StringBuffer(
    '<div class="chartbox"><div class="chart"><svg viewBox="0 0 $width $height" aria-label="分数曲线">',
  );
  for (final step in [0, 1, 2, 3, 4]) {
    final score = ceiling * step ~/ 4;
    chart.write(
      '<line x1="28" x2="546" y1="${y(score)}" y2="${y(score)}" class="cl-grid"/>'
      '<text x="23" y="${y(score) + 3}" text-anchor="end" class="cl-axis">$score</text>',
    );
  }
  for (final (index, values) in series.indexed) {
    if (index == 0) {
      final segment = <int>[];
      void flushArea() {
        if (segment.length > 1) {
          final path = [
            for (final (position, point) in segment.indexed)
              '${position == 0 ? 'M' : 'L'}${x(point)} ${y(values[point]!)}',
          ].join(' ');
          chart.write(
            '<path class="cl-area" d="$path L${x(segment.last)} ${y(0)} '
            'L${x(segment.first)} ${y(0)} Z"/>',
          );
        }
        segment.clear();
      }

      for (final (point, value) in values.indexed) {
        if (value == null) {
          flushArea();
        } else {
          segment.add(point);
        }
      }
      flushArea();
    }
    final lines = StringBuffer();
    var open = false;
    for (final (i, value) in values.indexed) {
      if (value == null) {
        open = false;
      } else {
        lines.write('${open ? 'L' : 'M'}${x(i)} ${y(value)} ');
        open = true;
      }
    }
    chart.write('<path class="cl-line s${index % 3 + 1}" d="$lines"/>');
    if (index == 0) {
      for (final (i, value) in values.indexed) {
        if (value != null)
          chart.write(
            '<circle cx="${x(i)}" cy="${y(value)}" r="3" class="cl-dot"/>',
          );
      }
    }
  }
  for (final (index, point) in points.indexed) {
    if (points.length <= 9 || index % 5 == 0 || index == points.length - 1) {
      chart.write(
        '<text x="${x(index)}" y="185" text-anchor="middle" class="cl-axis">${designText(point.label)}</text>',
      );
    }
    final hitWidth = points.length <= 1
        ? 38
        : (518 / (points.length - 1)).clamp(14, 44).round();
    chart.write(
      '<rect class="cl-hit" x="${x(index) - hitWidth ~/ 2}" y="10" width="$hitWidth" height="160" '
      'role="button" tabindex="0" aria-label="${designText(point.label)}" ${page.action(() => onOpen(point.anchor))}>'
      '<title>${designText(point.label)} · ${scoreText(point.value)}</title></rect>',
    );
  }
  chart.write('</svg></div><div class="legend">');
  const colors = ['primary', 'secondary', 'tertiary', 'on-surface-var'];
  for (final (index, label) in labels.indexed) {
    chart.write(
      '<span><i style="background:var(--${colors[index % colors.length]})"></i>${designText(label)}</span>',
    );
  }
  final gaps = points.where((point) => point.value == null).length;
  if (gaps > 0) chart.write('<span>缺分 $gaps 项</span>');
  chart.write('</div></div>');
  return chart.toString();
}

String designEmotionCalendar(
  DesignPage page,
  DateTime month,
  List<DayRecord> days,
  ValueChanged<String>? open,
) {
  final byDay = <int, DayRecord>{
    for (final day in days)
      if (day.year == month.year && day.month == month.month) day.day: day,
  };
  final count = DateTime(month.year, month.month + 1, 0).day;
  final chart = StringBuffer('<div class="chartbox"><div class="heat">');
  for (final weekday in ['一', '二', '三', '四', '五', '六', '日']) {
    chart.write('<span class="hd">$weekday</span>');
  }
  for (var offset = 1; offset < month.weekday; offset++) {
    chart.write('<span class="cell void" aria-hidden="true"></span>');
  }
  for (var index = 1; index <= count; index++) {
    final day = byDay[index];
    if (day == null) {
      chart.write('<span class="cell void">$index</span>');
      continue;
    }
    final tint = dayTint(day);
    final emotion = day.emotionType?.label;
    final label =
        '${day.date} ${tint.isNeutral ? '待评估' : '${emotion ?? ''} ${day.emotionScore ?? ''}'}';
    chart.write(
      '<button type="button" class="cell${tint.isNeutral ? ' pend' : ''}" style="background:${tintColor(tint)}" '
      'aria-label="${designText(label)}" title="${designText(label)}" '
      '${open == null ? 'disabled' : page.action(() => open(day.date))}>$index</button>',
    );
  }
  chart.write('</div></div>');
  return chart.toString();
}

String designEmotionKey({required bool expanded}) {
  if (!expanded) {
    return '<div class="heat-legend">${emotionFamilies.values.map((family) => '<span><i style="background:var(--emo-${family.$1})"></i>${family.$2}</span>').join()}</div>';
  }
  return '<div class="emotable">${emotionFamilies.entries.map((entry) {
    final family = entry.value;
    final ramp = core.EmotionBrightness.values.map((tier) => '<i style="background:${tintColor(core.EmotionTint(entry.key, tier))}"></i>').join();
    final labels = core.EmotionService.familyOf.entries.where((item) => item.value == entry.key).map((item) => item.key.label).join(' · ');
    return '<div class="et-row"><div class="et-ramp">$ramp</div>'
        '<div class="et-tx"><b>${family.$2}</b><span>${designText(labels)}</span></div></div>';
  }).join()}</div>';
}
