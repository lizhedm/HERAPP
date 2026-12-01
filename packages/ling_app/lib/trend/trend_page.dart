import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_components.dart';
import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../theme/ling_theme.dart';
import '../timewall/marks.dart';
import '../timewall/time_wall_data.dart';
import '../widgets/parts/ling_parts.dart';
import 'trend_chart.dart';
import 'trend_data.dart';
import 'trend_design.dart';

/// 趋势页。没有评估结果时给空状态，否则在曲线与情绪日历之间切换（需求 9）。
class TrendPage extends StatefulWidget {
  const TrendPage({
    super.key,
    required this.days,
    this.onOpenWall,
    this.onOpenDay,
    this.onOpenWeek,
    this.onOpenMonth,
    this.initialMetric = core.TrendMetric.OVERALL_SCORE,
    this.initialGrain = core.TrendGranularity.MONTH,
    this.overlay = false,
    this.perspective = 'me',
  });

  final List<DayRecord> days;
  final VoidCallback? onOpenWall;

  /// 周粒度的点与日历格子跳到日详情（需求 9.2、9.3）。
  final ValueChanged<String>? onOpenDay;

  /// 月粒度的点跳到月视图的周定位态，参数为该周周一。
  final ValueChanged<String>? onOpenWeek;

  /// 年粒度的点跳到该月，参数为 yyyy-mm-01。
  final ValueChanged<String>? onOpenMonth;
  final core.TrendMetric initialMetric;
  final core.TrendGranularity initialGrain;
  final bool overlay;
  final String perspective;

  @override
  State<TrendPage> createState() => _TrendPageState();
}

class _TrendPageState extends State<TrendPage> {
  TrendSeries get _series => TrendSeries(perspective: widget.perspective);
  late final Set<core.TrendMetric> _scoreSelected = {
    if (_series.isInteraction(widget.initialMetric))
      core.TrendMetric.OVERALL_SCORE
    else
      widget.initialMetric,
    if (widget.overlay)
      for (final (metric, _) in TrendSeries.metrics.take(4)) metric,
  };
  late final Set<core.TrendMetric> _interactionSelected = {
    if (_series.isInteraction(widget.initialMetric))
      widget.initialMetric
    else
      core.TrendMetric.MESSAGE_COUNT,
  };
  late core.TrendGranularity _grain = widget.initialGrain;
  var _calendar = false;
  var _legend = false;
  late DateTime _calendarMonth = widget.days.isEmpty
      ? DateTime(DateTime.now().year, DateTime.now().month)
      : DateTime.parse(
          '${widget.days.map((day) => day.date).reduce((a, b) => a.compareTo(b) > 0 ? a : b).substring(0, 7)}-01',
        );
  late ({String start, String end, String label}) _period =
      TrendSeries.currentPeriod(_grain, DateTime.now());

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    if (useDesignSurface) return _design(palette);
    if (!_series.hasAny(widget.days)) return _empty(palette);
    return Column(
      key: const ValueKey('trend-page'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LingAppBarLarge(title: '趋势'),
        _tabs(palette),
        Expanded(child: _calendar ? _calendarView(palette) : _curve(palette)),
      ],
    );
  }

  Widget _design(LingPalette palette) {
    final page = DesignPage(
      _legend
          ? 'emotion-key'
          : _calendar
          ? 'emotion-calendar'
          : 'trend',
    );
    if (_legend) {
      page.html =
          designHeader(
            '情绪色系',
            leading: page.iconButton(
              '‹',
              '返回',
              () => setState(() => _legend = false),
            ),
          ) +
          '<div class="content readable">${designEmotionKey(expanded: true)}</div>';
      return DesignSurface(page: page, theme: palette.theme);
    }
    final tabs =
        '<nav class="tabs" aria-label="趋势">'
        '${page.button('曲线', () => setState(() => _calendar = false), css: '', selected: !_calendar)}'
        '${page.button('情绪日历', () => setState(() => _calendar = true), css: '', selected: _calendar)}</nav>';
    String body;
    final hasAny = _series.hasAny(widget.days);
    if (!hasAny) {
      body =
          '<div class="content readable">${page.empty('还没有可用的趋势数据', '每日评估完成后会显示在这里。', '去时间墙看看', widget.onOpenWall)}</div>';
    } else if (_calendar) {
      void shift(int delta) => setState(
        () => _calendarMonth = DateTime(
          _calendarMonth.year,
          _calendarMonth.month + delta,
        ),
      );
      body =
          page.period(
            '${_calendarMonth.year} 年 ${_calendarMonth.month} 月',
            '',
            () => shift(-1),
            () => shift(1),
          ) +
          '<div class="content readable">${designEmotionCalendar(page, _calendarMonth, widget.days, widget.onOpenDay)}'
              '<h2 class="sec-ttl">情绪图例</h2>${designEmotionKey(expanded: false)}'
              '${page.button('完整情绪色系', () => setState(() => _legend = true), css: 'btn text')}</div>';
    } else {
      final scoreMetrics = _scoreSelected.toList();
      final interactionMetrics = _interactionSelected.toList();
      String metricLabel(core.TrendMetric metric) =>
          TrendSeries.metrics.firstWhere((entry) => entry.$1 == metric).$2;
      String chartFor(List<core.TrendMetric> metrics) {
        if (metrics.isEmpty) return '';
        final lines = metrics.map(_inPeriod).toList();
        return designTrendChart(
          page,
          lines.first,
          lines
              .map((line) => line.map((point) => point.value).toList())
              .toList(),
          metrics.map(metricLabel).toList(),
          _openPoint,
        );
      }

      final weather = core.WeatherService.periodWeather([
        for (final day in widget.days)
          if (_inside(day.date) && day.weatherScore() != null)
            day.weatherScore()!,
      ]).weather;
      final grainLabel = ['周', '月', '年'][_grain.index];
      String metricControls(bool interaction) {
        final selected = interaction ? _interactionSelected : _scoreSelected;
        return '<div class="ctrls"><div class="ctrl-row"><span class="ctrl-k">指标</span><div class="chips scroll">'
            '${TrendSeries.metrics.where((entry) => _series.isInteraction(entry.$1) == interaction).map((entry) => page.button(entry.$2, () => _toggleMetric(entry.$1), css: 'chip', selected: selected.contains(entry.$1))).join()}'
            '</div></div></div>';
      }

      body =
          page.period(
            _period.label,
            '${designWeather(weather)} ${weatherLabel(weather)} · $grainLabel粒度',
            () => _shift(-1),
            () => _shift(1),
          ) +
          '<div class="content readable"><div class="ctrls"><div class="ctrl-row"><span class="ctrl-k">粒度</span><div class="segd">'
              '${core.TrendGranularity.values.indexed.map((item) => page.button(['周', '月', '年'][item.$1], () => _changeGrain(item.$2), css: '', selected: _grain == item.$2)).join()}'
              '</div></div></div>'
              '<h2 class="sec-ttl">评分趋势</h2>${metricControls(false)}${chartFor(scoreMetrics)}'
              '<h2 class="sec-ttl">互动统计</h2>${metricControls(true)}${chartFor(interactionMetrics)}</div>';
    }
    page.html = designTrendFrame(tabs, body, empty: !hasAny);
    return DesignSurface(page: page, theme: palette.theme);
  }

  bool _inside(String date) =>
      date.compareTo(_period.start) >= 0 && date.compareTo(_period.end) <= 0;
  List<TrendPoint> _inPeriod(core.TrendMetric metric) => _series.points(
    widget.days,
    metric,
    _grain,
    periodStart: _period.start,
    periodEnd: _period.end,
  );
  void _toggleMetric(core.TrendMetric metric) => setState(() {
    final selected = _series.isInteraction(metric)
        ? _interactionSelected
        : _scoreSelected;
    if (selected.contains(metric)) {
      if (selected.length > 1) selected.remove(metric);
    } else {
      selected.add(metric);
    }
  });
  void _shift(int delta) =>
      setState(() => _period = TrendSeries.shift(_grain, _period.start, delta));
  void _changeGrain(core.TrendGranularity grain) => setState(() {
    _grain = grain;
    _period = TrendSeries.currentPeriod(grain, DateTime.now());
  });

  Widget _tabs(LingPalette palette) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _tab(
            palette,
            '曲线',
            !_calendar,
            () => setState(() => _calendar = false),
          ),
          const SizedBox(width: 24),
          _tab(
            palette,
            '情绪日历',
            _calendar,
            () => setState(() => _calendar = true),
          ),
        ],
      ),
    );
  }

  Widget _tab(
    LingPalette palette,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return InkWell(
      key: ValueKey('trend-tab-$label'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? palette.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.onSurface : palette.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _curve(LingPalette palette) {
    final points = _inPeriod(_scoreSelected.first);
    final scoreMetrics = _scoreSelected.toList();
    final interactionMetrics = _interactionSelected.toList();
    Widget chartFor(List<core.TrendMetric> metrics) => _chartBox(
      palette,
      [
        for (final metric in metrics)
          [for (final point in _inPeriod(metric)) point.value],
      ],
      _inPeriod(metrics.first),
      [
        for (final metric in metrics)
          TrendSeries.metrics.firstWhere((entry) => entry.$1 == metric).$2,
      ],
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _periodBar(palette),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                '粒度',
                style: TextStyle(fontSize: 12, color: palette.onSurfaceVariant),
              ),
              const SizedBox(width: 14),
              for (final grain in core.TrendGranularity.values)
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: ChoiceChip(
                    key: ValueKey('grain-${grain.name}'),
                    label: Text(switch (grain) {
                      core.TrendGranularity.WEEK => '周',
                      core.TrendGranularity.MONTH => '月',
                      core.TrendGranularity.YEAR => '年',
                    }),
                    selected: _grain == grain,
                    showCheckmark: false,
                    selectedColor: palette.primaryContainer,
                    onSelected: (_) => _changeGrain(grain),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (points.isEmpty)
            Text('这个周期还没有分数', style: TextStyle(color: palette.onSurfaceVariant))
          else ...[
            Text(
              '评分趋势',
              style: TextStyle(
                color: palette.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            _metricChips(false),
            chartFor(scoreMetrics),
            const SizedBox(height: 16),
            Text(
              '互动统计',
              style: TextStyle(
                color: palette.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            _metricChips(true),
            chartFor(interactionMetrics),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _metricChips(bool interaction) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final metric in TrendSeries.metrics)
          if (_series.isInteraction(metric.$1) == interaction)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                key: ValueKey(
                  '${interaction ? 'interaction' : 'score'}-metric-${metric.$1.name}',
                ),
                label: Text(metric.$2),
                selected: (interaction ? _interactionSelected : _scoreSelected)
                    .contains(metric.$1),
                onSelected: (_) => _toggleMetric(metric.$1),
              ),
            ),
      ],
    ),
  );

  Widget _chartBox(
    LingPalette palette,
    List<List<int?>> series,
    List<TrendPoint> points,
    List<String> labels,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 13, 12, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(palette.cardRadius),
        border: Border.all(color: palette.outline),
        boxShadow: palette.elevation,
      ),
      child: TrendChart(
        series: series,
        points: points,
        metricLabels: labels,
        onPointTap: _openPoint,
      ),
    );
  }

  Widget _periodBar(LingPalette palette) {
    return Row(
      children: [
        IconButton(
          key: const ValueKey('trend-prev'),
          tooltip: '上一周期',
          onPressed: () => setState(
            () => _period = TrendSeries.shift(_grain, _period.start, -1),
          ),
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            _period.label,
            key: const ValueKey('trend-period'),
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          key: const ValueKey('trend-next'),
          tooltip: '下一周期',
          onPressed: () => setState(
            () => _period = TrendSeries.shift(_grain, _period.start, 1),
          ),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  void _openPoint(String anchor) {
    switch (_grain) {
      case core.TrendGranularity.WEEK:
        widget.onOpenDay?.call(anchor);
      case core.TrendGranularity.MONTH:
        widget.onOpenWeek?.call(anchor);
      case core.TrendGranularity.YEAR:
        widget.onOpenMonth?.call(anchor);
    }
  }

  Widget _calendarView(LingPalette palette) {
    final byDay = {
      for (final day in widget.days)
        if (day.year == _calendarMonth.year &&
            day.month == _calendarMonth.month)
          day.day: day,
    };
    final count = DateTime(
      _calendarMonth.year,
      _calendarMonth.month + 1,
      0,
    ).day;
    final firstWeekday = _calendarMonth.weekday - 1;
    Widget dateCell(int date) {
      final day = byDay[date];
      final tint = day == null
          ? const core.EmotionTint.neutral()
          : dayTint(day);
      final color = tint.isNeutral
          ? palette.emotionNeutral.withValues(alpha: .25)
          : palette
                .emotionColor(tint.family)
                .withValues(
                  alpha: (day!.emotionScore ?? 100).clamp(25, 100) / 100,
                );
      final dateText =
          '${_calendarMonth.year}-'
          '${_calendarMonth.month.toString().padLeft(2, '0')}-'
          '${date.toString().padLeft(2, '0')}';
      return InkWell(
        key: ValueKey('calendar-day-$date'),
        onTap: day == null ? null : () => widget.onOpenDay?.call(day.date),
        child: Container(
          key: day == null ? null : ValueKey('emotion-cell-$dateText'),
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: palette.outlineVariant),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Stack(
            children: [
              Center(
                child: Text('$date', style: const TextStyle(fontSize: 11)),
              ),
              if (day != null)
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: WeatherIcon(
                    day.weather(const core.WeatherService()),
                    size: 11,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: const ValueKey('emotion-calendar'),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(palette.space(2)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LingPeriodNav(
              label: '${_calendarMonth.year} 年 ${_calendarMonth.month} 月',
              previousKey: const ValueKey('calendar-prev'),
              nextKey: const ValueKey('calendar-next'),
              onPrevious: () => setState(
                () => _calendarMonth = DateTime(
                  _calendarMonth.year,
                  _calendarMonth.month - 1,
                ),
              ),
              onNext: () => setState(
                () => _calendarMonth = DateTime(
                  _calendarMonth.year,
                  _calendarMonth.month + 1,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border.all(color: palette.outline),
                borderRadius: BorderRadius.circular(palette.cardRadius),
              ),
              child: GridView.count(
                key: const ValueKey('calendar-month-grid'),
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final label in const ['一', '二', '三', '四', '五', '六', '日'])
                    Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ),
                  for (var index = 0; index < firstWeekday; index++)
                    const SizedBox.shrink(),
                  for (var date = 1; date <= count; date++) dateCell(date),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '情绪图例',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: palette.onSurface,
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final entry in emotionFamilies.entries)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        color: palette.emotionColor(entry.key),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        entry.value.$2,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => setState(() => _legend = !_legend),
              child: Text(_legend ? '收起情绪色系' : '完整情绪色系'),
            ),
            if (_legend)
              for (final entry in emotionFamilies.entries)
                ListTile(
                  leading: WeatherIcon(
                    core.WeatherType.PENDING,
                    key: ValueKey('legend-${entry.key.name}'),
                  ),
                  title: Text(entry.value.$2),
                ),
          ],
        ),
      ),
    );
  }

  Widget _empty(LingPalette palette) {
    return KeyedSubtree(
      key: const ValueKey('trend-empty'),
      child: LingEmptyState(
        title: '还没有可用的趋势数据',
        description: '完成聊天记录同步并生成每日评估后，这里会显示分数曲线与情绪日历',
        actions: [
          TextButton(
            key: const ValueKey('trend-to-wall'),
            onPressed: widget.onOpenWall,
            child: const Text('去时间墙看看'),
          ),
        ],
      ),
    );
  }
}
