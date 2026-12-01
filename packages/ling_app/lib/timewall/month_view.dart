import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';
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
          palette: palette,
          descending: descending,
          onOrderChanged: onOrderChanged,
          onPrevious: onPreviousMonth,
          onNext: onNextMonth,
          onOpenPicker: onOpenMonthPicker,
        ),
        if (weekFocus != null)
          _WeekBanner(
            focus: weekFocus!,
            palette: palette,
            onShowWholeMonth: onShowWholeMonth,
          ),
        Expanded(
          child: GridView.builder(
            key: const ValueKey('day-grid'),
            controller: scrollController,
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: kDayCardAspectRatio,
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
          ),
        ),
      ],
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({
    required this.year,
    required this.month,
    required this.summary,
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
  final LingPalette palette;
  final bool descending;
  final ValueChanged<bool>? onOrderChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOpenPicker;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('month-summary'),
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: LingPeriodNav(
                  label: '$year 年 $month 月',
                  onPrevious: onPrevious,
                  onNext: onNext,
                  onLabelTap: onOpenPicker,
                  previousKey: const ValueKey('month-prev'),
                  labelKey: const ValueKey('month-title'),
                  nextKey: const ValueKey('month-next'),
                ),
              ),
              IconButton(
                key: const ValueKey('month-sort-toggle'),
                tooltip: descending ? '当前倒序，点击切换为正序' : '当前正序，点击切换为倒序',
                onPressed: onOrderChanged == null
                    ? null
                    : () => onOrderChanged!(!descending),
                icon: Icon(
                  descending ? Icons.arrow_downward : Icons.arrow_upward,
                  size: 20,
                ),
              ),
            ],
          ),
          Row(
            key: const ValueKey('month-averages'),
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
                      style: TextStyle(fontSize: 11, color: palette.onSurface),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              _metric(
                '平均总分',
                scoreText(summary.averageOverall),
                const ValueKey('month-overall'),
              ),
              const SizedBox(width: 16),
              _metric(
                '平均亲密度',
                scoreText(summary.averageIntimacy),
                const ValueKey('month-intimacy'),
              ),
              const SizedBox(width: 16),
              _metric(
                '已评估',
                '${summary.evaluatedDays}',
                const ValueKey('month-evaluated'),
              ),
            ],
          ),
        ],
      ),
    );
  }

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
