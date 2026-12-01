import 'dart:math' as math;

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import 'day_card.dart';
import 'marks.dart';
import 'time_wall_data.dart';

/// 一次月视图浏览期间的卡片状态。
///
/// 进入时全部按 [defaultFace] 初始化；单张切换只活在这次浏览里，
/// 离开月视图后由调用方丢弃，不写入数据库（需求 4.6）。
class MonthCardStates {
  MonthCardStates(this.defaultFace);

  final core.CardState defaultFace;
  final Map<String, core.CardState> _overrides = {};

  core.CardState of(String date) => _overrides[date] ?? defaultFace;

  /// 封面 → 一句话总结 → 封面。
  void toggle(String date) {
    _overrides[date] = of(date) == core.CardState.COVER
        ? core.CardState.SUMMARY
        : core.CardState.COVER;
  }

  bool get hasBulkToggle => false;
}

/// 周定位态。跨月的日期不在本月高亮范围内（需求 4.5）。
class WeekFocus {
  const WeekFocus({
    required this.label,
    required this.dates,
    required this.weather,
    required this.averageOverall,
  });

  /// 例如「2026 年第 46 周 · 11/9-11/15」。
  final String label;

  /// 落在当前月份内、需要高亮的日期。
  final Set<String> dates;
  final core.WeatherType weather;
  final int? averageOverall;
}

/// 月视图。日卡片 2 列排列，顶部切换月份并展示本月摘要（需求 4.4、4.5）。
class MonthView extends StatelessWidget {
  const MonthView({
    super.key,
    required this.year,
    required this.month,
    required this.days,
    this.anniversaries = const [],
    this.today,
    this.descending = true,
    this.onOrderChanged,
    required this.summary,
    required this.states,
    required this.onToggle,
    required this.onOpenDay,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onOpenMonthPicker,
    this.onLongPress,
    this.weekFocus,
    this.onShowWholeMonth,
    this.scrollController,
    this.contentHidden = false,
  });

  final int year;
  final int month;
  final List<DayRecord> days;
  final List<core.Anniversary> anniversaries;
  final DateTime? today;
  final bool descending;
  final ValueChanged<bool>? onOrderChanged;
  final PeriodSummary summary;
  final MonthCardStates states;
  final ValueChanged<DayRecord> onToggle;
  final ValueChanged<DayRecord> onOpenDay;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onOpenMonthPicker;
  final ValueChanged<DayRecord>? onLongPress;
  final WeekFocus? weekFocus;
  final VoidCallback? onShowWholeMonth;
  final ScrollController? scrollController;
  final bool contentHidden;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Column(
      key: ValueKey('month-view-$year-$month'),
      children: [
        _MonthSwitcher(
          year: year,
          month: month,
          summary: summary,
          highlightCount: days.where((day) => day.highlight).length,
          pendingCount: days
              .where(
                (day) =>
                    !day.synced || (day.messageCount > 0 && !day.evaluated),
              )
              .length,
          palette: palette,
          descending: descending,
          onOrderChanged: onOrderChanged,
          onPrevious: onPreviousMonth,
          onNext: onNextMonth,
          onOpenPicker: onOpenMonthPicker,
        ),
        if (weekFocus == null)
          _WallLegend(palette: palette, face: states.defaultFace),
        if (weekFocus != null)
          _WeekBanner(
            focus: weekFocus!,
            palette: palette,
            onShowWholeMonth: onShowWholeMonth,
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = (constraints.maxWidth - 43) / 2;
              // 174px 是标准手机下的卡宽；更窄时为 120 字总结补足行高。
              final narrowHeight =
                  174 / kDayCardAspectRatio +
                  math.max(0, 174 - cardWidth) * 1.8;
              return GridView.builder(
                key: const ValueKey('day-grid'),
                controller: scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 11,
                  crossAxisSpacing: 11,
                  childAspectRatio: kDayCardAspectRatio,
                  mainAxisExtent: cardWidth < 174 ? narrowHeight : null,
                ),
                itemCount: days.length,
                itemBuilder: (context, index) {
                  final day = descending
                      ? days[days.length - 1 - index]
                      : days[index];
                  final date = DateTime.parse(day.date);
                  final matching = [
                    for (final item in anniversaries)
                      if (const core.AnniversaryService().occursOn(item, date))
                        item,
                  ];
                  return DayCard(
                    key: ValueKey('day-${day.date}'),
                    record: contentHidden ? day.copyWith(hidden: true) : day,
                    anniversaries: matching,
                    allAnniversaries: anniversaries,
                    isToday:
                        today != null &&
                        day.date == today!.toIso8601String().substring(0, 10),
                    face: states.of(day.date),
                    highlighted: weekFocus?.dates.contains(day.date) ?? false,
                    onToggle: () => onToggle(day),
                    onOpen: () => onOpenDay(day),
                    onLongPress: onLongPress == null
                        ? null
                        : () => onLongPress!(day),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WallLegend extends StatelessWidget {
  const _WallLegend({required this.palette, required this.face});

  static const _levelColors = [
    Color(0xFF7E654B),
    Color(0xFF9B764E),
    Color(0xFFB8864F),
    Color(0xFFD6974F),
    Color(0xFFF4A84E),
  ];

  final LingPalette palette;
  final core.CardState face;

  @override
  Widget build(BuildContext context) {
    final ramp = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var level = 0; level < 5; level++)
          Container(
            key: ValueKey('wall-level-${level + 1}'),
            width: 15,
            height: 10,
            margin: const EdgeInsets.only(right: 2),
            color: _levelColors[level],
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 360;
        return Padding(
          key: const ValueKey('wall-legend'),
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 5),
          child: Flex(
            direction: narrow ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: narrow
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '封面等级 ',
                    style: TextStyle(
                      fontSize: 10,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                  ramp,
                  Text(
                    ' L1→L5',
                    style: TextStyle(
                      fontSize: 10,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (narrow)
                Text(
                  '默认态 ${face == core.CardState.COVER ? '封面' : '一句话总结'} · 轻点卡片按张切换',
                  style: TextStyle(
                    fontSize: 10,
                    color: palette.onSurfaceVariant,
                  ),
                )
              else
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '默认态 ${face == core.CardState.COVER ? '封面' : '一句话总结'} · 轻点卡片按张切换',
                      style: TextStyle(
                        fontSize: 10,
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({
    required this.year,
    required this.month,
    required this.summary,
    required this.highlightCount,
    required this.pendingCount,
    required this.palette,
    required this.descending,
    required this.onOrderChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onOpenPicker,
  });

  final int year;
  final int month;
  final PeriodSummary summary;
  final int highlightCount;
  final int pendingCount;
  final LingPalette palette;
  final bool descending;
  final ValueChanged<bool>? onOrderChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenPicker;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: palette.outlineVariant)),
      ),
      child: Padding(
        key: const ValueKey('month-summary'),
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('month-prev'),
                  tooltip: '上一个月',
                  onPressed: onPrevious,
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  icon: const Icon(Icons.chevron_left, size: 18),
                ),
                Expanded(
                  child: InkWell(
                    key: const ValueKey('month-title'),
                    onTap: onOpenPicker,
                    child: Column(
                      children: [
                        Text(
                          '$year 年 $month 月',
                          style: TextStyle(
                            fontFamily: palette.displayFont,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        SizedBox(
                          height: 16,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              key: const ValueKey('month-averages'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                WeatherIcon(summary.weather, size: 11),
                                Text(
                                  ' ${weatherLabel(summary.weather)} · 均分 ',
                                  style: _subStyle(),
                                ),
                                Text(
                                  scoreText(summary.averageOverall),
                                  key: const ValueKey('month-overall'),
                                  style: _subStyle(),
                                ),
                                Text(' · 亲密度 ', style: _subStyle()),
                                Text(
                                  scoreText(summary.averageIntimacy),
                                  key: const ValueKey('month-intimacy'),
                                  style: _subStyle(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('month-next'),
                  tooltip: '下一个月',
                  onPressed: onNext,
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  icon: const Icon(Icons.chevron_right, size: 18),
                ),
                IconButton(
                  key: const ValueKey('month-sort-toggle'),
                  tooltip: descending ? '当前倒序，点击切换为正序' : '当前正序，点击切换为倒序',
                  onPressed: onOrderChanged == null
                      ? null
                      : () => onOrderChanged!(!descending),
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 40,
                  ),
                  icon: Icon(
                    descending ? Icons.arrow_downward : Icons.arrow_upward,
                    size: 20,
                  ),
                ),
              ],
            ),
            Row(
              key: const ValueKey('month-counts'),
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: palette.primaryContainer,
                    border: Border.all(color: palette.outlineVariant),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      WeatherIcon(summary.weather, size: 24),
                      Text(
                        weatherLabel(summary.weather),
                        key: const ValueKey('month-weather'),
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metric(
                    '已同步',
                    '${summary.recordedDays}',
                    const ValueKey('month-recorded'),
                  ),
                ),
                Expanded(
                  child: _metric(
                    '已评估',
                    '${summary.evaluatedDays}',
                    const ValueKey('month-evaluated'),
                  ),
                ),
                Expanded(
                  child: _metric(
                    '高光',
                    '$highlightCount',
                    const ValueKey('month-highlight-count'),
                  ),
                ),
                Expanded(
                  child: _metric(
                    '待处理',
                    '$pendingCount',
                    const ValueKey('month-pending-count'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  TextStyle _subStyle() =>
      TextStyle(fontSize: 10, color: palette.onSurfaceVariant);

  Widget _metric(String label, String value, Key key) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: 10, color: palette.onSurfaceVariant),
      ),
      Text(
        value,
        key: key,
        style: TextStyle(
          fontSize: 15,
          fontFamily: palette.numberFont,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _WeekBanner extends StatelessWidget {
  const _WeekBanner({
    required this.focus,
    required this.palette,
    required this.onShowWholeMonth,
  });

  final WeekFocus focus;
  final LingPalette palette;
  final VoidCallback? onShowWholeMonth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('week-banner'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${focus.label} · 周天气 ${weatherLabel(focus.weather)} · 均分 ${scoreText(focus.averageOverall)}',
              key: const ValueKey('week-summary'),
              style: TextStyle(fontSize: 12, color: palette.onSurfaceVariant),
            ),
          ),
          TextButton(
            key: const ValueKey('show-whole-month'),
            onPressed: onShowWholeMonth,
            child: const Text('显示全月'),
          ),
        ],
      ),
    );
  }
}
