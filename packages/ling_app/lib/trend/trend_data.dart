import 'package:ling_core/ling_core.dart' as core;

import '../timewall/time_wall_data.dart';

/// 曲线上的一个点。值为 null 时该点断开，不连线、不补零（需求 9.2）。
class TrendPoint {
  const TrendPoint({
    required this.label,
    required this.value,
    required this.anchor,
  });

  final String label;
  final int? value;

  /// 点击后跳转的日期。周、月粒度是当天，年粒度是该月 1 日。
  final String anchor;
}

/// 趋势页的聚合。只取 SUCCESS 与 STALE 的日期，其余日期断开。
class TrendSeries {
  const TrendSeries({this.perspective = 'me'});
  final String perspective;

  static const metrics = [
    (core.TrendMetric.OVERALL_SCORE, '总分'),
    (core.TrendMetric.INTIMACY_SCORE, '亲密度'),
    (core.TrendMetric.EMOTION_SCORE, '情绪分'),
    (core.TrendMetric.COMMUNICATION_BALANCE, '沟通比'),
    (core.TrendMetric.MESSAGE_COUNT, '消息总条数'),
    (core.TrendMetric.CHAR_COUNT, '消息总字数'),
    (core.TrendMetric.ME_COUNT, '我的条数'),
    (core.TrendMetric.TA_COUNT, 'TA的条数'),
    (core.TrendMetric.ME_CHARS, '我的字数'),
    (core.TrendMetric.TA_CHARS, 'TA的字数'),
    (core.TrendMetric.SEGMENT_COUNT, '对话段数'),
    (core.TrendMetric.LONGEST_SEGMENT, '最长对话条数'),
  ];

  bool isInteraction(core.TrendMetric metric) =>
      metric.index >= core.TrendMetric.MESSAGE_COUNT.index;

  int? valueOf(DayRecord? day, core.TrendMetric metric) {
    if (day == null) return null;
    return switch (metric) {
      core.TrendMetric.OVERALL_SCORE => day.overallScore,
      core.TrendMetric.INTIMACY_SCORE => day.intimacyScore,
      core.TrendMetric.EMOTION_SCORE => day.emotionScore,
      core.TrendMetric.COMMUNICATION_BALANCE => day.balance,
      core.TrendMetric.MESSAGE_COUNT => day.interaction['messageCount'],
      core.TrendMetric.CHAR_COUNT => day.interaction['charCount'],
      core.TrendMetric.ME_COUNT =>
        day.interaction[perspective == 'ta' ? 'taCount' : 'meCount'],
      core.TrendMetric.TA_COUNT =>
        day.interaction[perspective == 'ta' ? 'meCount' : 'taCount'],
      core.TrendMetric.ME_CHARS =>
        day.interaction[perspective == 'ta' ? 'taChars' : 'meChars'],
      core.TrendMetric.TA_CHARS =>
        day.interaction[perspective == 'ta' ? 'meChars' : 'taChars'],
      core.TrendMetric.SEGMENT_COUNT => day.interaction['segmentCount'],
      core.TrendMetric.LONGEST_SEGMENT =>
        day.interaction['longestSegmentLength'],
    };
  }

  /// 周粒度固定 7 天，月粒度固定整月天数，年粒度固定 12 个月。
  /// 缺少评估的日期保留 null 点，图表因此不会把时间轴压缩。
  List<TrendPoint> points(
    List<DayRecord> days,
    core.TrendMetric metric,
    core.TrendGranularity grain, {
    String? periodStart,
    String? periodEnd,
  }) {
    final counted = [
      for (final day in days)
        if (isInteraction(metric) ? day.synced : day.countsInAggregate) day,
    ];
    final start = periodStart == null
        ? _defaultStart(counted, grain)
        : DateTime.parse(periodStart);
    final end = periodEnd == null
        ? _defaultEnd(start, grain)
        : DateTime.parse(periodEnd);
    final byDate = {for (final day in counted) day.date: day};
    return switch (grain) {
      core.TrendGranularity.WEEK => [
        for (
          var date = start;
          !date.isAfter(end);
          date = date.add(const Duration(days: 1))
        )
          TrendPoint(
            label: '${date.month}/${date.day}',
            value: valueOf(byDate[_stamp(date)], metric),
            anchor: _stamp(date),
          ),
      ],
      core.TrendGranularity.MONTH => [
        for (
          var date = start;
          !date.isAfter(end);
          date = date.add(const Duration(days: 1))
        )
          TrendPoint(
            label: '${date.month}/${date.day}',
            value: valueOf(byDate[_stamp(date)], metric),
            anchor: _stamp(date),
          ),
      ],
      core.TrendGranularity.YEAR => [
        for (var month = 1; month <= 12; month++)
          TrendPoint(
            label: '$month 月',
            value: _monthlyValue(metric, [
              for (final day in counted)
                if (day.year == start.year && day.month == month)
                  valueOf(day, metric),
            ]),
            anchor: '${start.year}-${month.toString().padLeft(2, '0')}-01',
          ),
      ],
    };
  }

  bool hasAny(List<DayRecord> days) =>
      days.any((day) => day.countsInAggregate || day.interaction.isNotEmpty);

  /// 包含今天的当前周期。周从周一开始，月与年从 1 号开始。
  static ({String start, String end, String label}) currentPeriod(
    core.TrendGranularity grain,
    DateTime today,
  ) {
    String stamp(DateTime date) =>
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    switch (grain) {
      case core.TrendGranularity.WEEK:
        final start = DateTime(
          today.year,
          today.month,
          today.day,
        ).subtract(Duration(days: today.weekday - 1));
        final end = start.add(const Duration(days: 6));
        return (
          start: stamp(start),
          end: stamp(end),
          label: '${stamp(start)} 至 ${stamp(end)}',
        );
      case core.TrendGranularity.MONTH:
        final start = DateTime(today.year, today.month, 1);
        final end = DateTime(today.year, today.month + 1, 0);
        return (
          start: stamp(start),
          end: stamp(end),
          label: '${today.year} 年 ${today.month} 月',
        );
      case core.TrendGranularity.YEAR:
        return (
          start: '${today.year}-01-01',
          end: '${today.year}-12-31',
          label: '${today.year} 年',
        );
    }
  }

  static ({String start, String end, String label}) shift(
    core.TrendGranularity grain,
    String start,
    int direction,
  ) {
    final parsed = DateTime.parse(start);
    switch (grain) {
      case core.TrendGranularity.WEEK:
        return currentPeriod(grain, parsed.add(Duration(days: 7 * direction)));
      case core.TrendGranularity.MONTH:
        return currentPeriod(
          grain,
          DateTime(parsed.year, parsed.month + direction, 1),
        );
      case core.TrendGranularity.YEAR:
        return currentPeriod(grain, DateTime(parsed.year + direction, 1, 1));
    }
  }

  String _stamp(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  DateTime _defaultStart(List<DayRecord> days, core.TrendGranularity grain) {
    final first = days.isEmpty
        ? DateTime.now()
        : DateTime.parse(days.first.date);
    return switch (grain) {
      core.TrendGranularity.WEEK => first.subtract(
        Duration(days: first.weekday - 1),
      ),
      core.TrendGranularity.MONTH => DateTime(first.year, first.month, 1),
      core.TrendGranularity.YEAR => DateTime(first.year, 1, 1),
    };
  }

  DateTime _defaultEnd(DateTime start, core.TrendGranularity grain) =>
      switch (grain) {
        core.TrendGranularity.WEEK => start.add(const Duration(days: 6)),
        core.TrendGranularity.MONTH => DateTime(start.year, start.month + 1, 0),
        core.TrendGranularity.YEAR => DateTime(start.year, 12, 31),
      };

  int? _average(List<int?> values) {
    final present = [
      for (final value in values)
        if (value != null) value,
    ];
    if (present.isEmpty) return null;
    return (present.reduce((a, b) => a + b) / present.length).round();
  }

  int? _monthlyValue(core.TrendMetric metric, List<int?> values) {
    final present = values.whereType<int>().toList();
    if (present.isEmpty) return null;
    if (metric == core.TrendMetric.LONGEST_SEGMENT) {
      return present.reduce((a, b) => a > b ? a : b);
    }
    if (isInteraction(metric)) return present.reduce((a, b) => a + b);
    return _average(present);
  }
}
