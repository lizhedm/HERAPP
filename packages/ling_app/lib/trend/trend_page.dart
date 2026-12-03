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

// E2 uses the same 24 opaque oklch swatches as the design calendar.
const _calendarTones = <core.EmotionColorFamily, List<Color>>{
  core.EmotionColorFamily.WARM_YELLOW: [
    Color(0xFF5D5233),
    Color(0xFF806B30),
    Color(0xFFB5963E),
    Color(0xFFDEB63B),
  ],
  core.EmotionColorFamily.PINK: [
    Color(0xFF69484C),
    Color(0xFF955A61),
    Color(0xFFD37D88),
    Color(0xFFFC9AA6),
  ],
  core.EmotionColorFamily.LIGHT_GREEN: [
    Color(0xFF425946),
    Color(0xFF4E7957),
    Color(0xFF6BAB79),
    Color(0xFF7AD28E),
  ],
  core.EmotionColorFamily.LIGHT_BLUE: [
    Color(0xFF3E5668),
    Color(0xFF497292),
    Color(0xFF62A1D1),
    Color(0xFF7AC3FB),
  ],
  core.EmotionColorFamily.ORANGE_RED: [
    Color(0xFF744433),
    Color(0xFFA1553A),
    Color(0xFFE27852),
    Color(0xFFFC9F7F),
  ],
  core.EmotionColorFamily.GRAY_BROWN: [
    Color(0xFF57514A),
    Color(0xFF756B60),
    Color(0xFFA79785),
    Color(0xFFCCB79E),
  ],
};

const _calendarHue = <core.EmotionColorFamily, int>{
  core.EmotionColorFamily.WARM_YELLOW: 90,
  core.EmotionColorFamily.PINK: 12,
  core.EmotionColorFamily.LIGHT_GREEN: 150,
  core.EmotionColorFamily.LIGHT_BLUE: 243,
  core.EmotionColorFamily.ORANGE_RED: 40,
  core.EmotionColorFamily.GRAY_BROWN: 72,
};

int _toneIndex(core.EmotionBrightness brightness) => 3 - brightness.index;

Color _calendarColor(core.EmotionTint tint, LingPalette palette) =>
    tint.isNeutral
    ? palette.emotionNeutral
    : _calendarTones[tint.family]![_toneIndex(tint.brightness!)];

Color _calendarInk(core.EmotionTint tint, LingPalette palette) => tint.isNeutral
    ? palette.onSurface
    : _toneIndex(tint.brightness!) <= 1
    ? const Color(0xFFFCFCFC)
    : const Color(0xFF1B150F);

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
    this.initialInteractionMetric = core.TrendMetric.MESSAGE_COUNT,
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
  final core.TrendMetric initialInteractionMetric;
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
    _series.isInteraction(widget.initialInteractionMetric)
        ? widget.initialInteractionMetric
        : core.TrendMetric.MESSAGE_COUNT,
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
    if (_legend) return _emotionKeyPage(palette);
    return Column(
      key: const ValueKey('trend-page'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LingAppBarLarge(title: '趋势'),
        _tabs(palette),
        Expanded(
          child: !_series.hasAny(widget.days)
              ? _empty(palette)
              : _calendar
              ? _calendarView(palette)
              : _curve(palette),
        ),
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
      String metricLabel(core.TrendMetric metric) => TrendSeries.labelOf(metric);
      String chartFor(List<core.TrendMetric> metrics) {
        if (metrics.isEmpty) return '';
        final chartMetrics = [
          for (final metric in metrics) ...TrendSeries.chartMetricsFor(metric),
        ];
        final lines = chartMetrics.map(_inPeriod).toList();
        return designTrendChart(
          page,
          lines.first,
          lines
              .map((line) => line.map((point) => point.value).toList())
              .toList(),
          chartMetrics.map(metricLabel).toList(),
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
            '${(interaction ? TrendSeries.interactionMetrics : TrendSeries.scoreMetrics).map((entry) => page.button(entry.$2, () => _toggleMetric(entry.$1), css: 'chip', selected: selected.contains(entry.$1))).join()}'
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
    Widget chartFor(List<core.TrendMetric> metrics) {
      final chartMetrics = [
        for (final metric in metrics) ...TrendSeries.chartMetricsFor(metric),
      ];
      return _chartBox(
        palette,
        [
          for (final metric in chartMetrics)
            [for (final point in _inPeriod(metric)) point.value],
        ],
        _inPeriod(chartMetrics.first),
        [for (final metric in chartMetrics) TrendSeries.labelOf(metric)],
      );
    }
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
        for (final metric in
            (interaction ? TrendSeries.interactionMetrics : TrendSeries.scoreMetrics))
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
      final color = day == null
          ? palette.surfaceContainerLow
          : _calendarColor(tint, palette);
      final ink = day == null
          ? palette.onSurfaceVariant
          : _calendarInk(tint, palette);
      final dateText =
          '${_calendarMonth.year}-'
          '${_calendarMonth.month.toString().padLeft(2, '0')}-'
          '${date.toString().padLeft(2, '0')}';
      return InkWell(
        key: ValueKey('calendar-day-$date'),
        onTap: day == null ? null : () => widget.onOpenDay?.call(day.date),
        child: Container(
          key: day == null ? null : ValueKey('emotion-cell-$dateText'),
          decoration: BoxDecoration(
            color: color,
            border: Border.all(
              color: palette.isColorField
                  ? palette.outline
                  : palette.outlineVariant.withValues(alpha: .35),
            ),
            borderRadius: BorderRadius.circular(palette.cardRadius * .35),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$date',
                style: TextStyle(
                  fontFamily: palette.numberFont,
                  fontSize: 10,
                  fontWeight: palette.numberWeight,
                  color: ink,
                ),
              ),
              if (day != null) ...[
                const SizedBox(height: 1),
                WeatherIcon(
                  day.weather(const core.WeatherService()),
                  size: 12,
                  color: ink,
                ),
              ],
            ],
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: const ValueKey('emotion-calendar'),
      child: Column(
        children: [
          Container(
            key: const ValueKey('calendar-period-band'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: palette.isFrostedGlass
                  ? Colors.transparent
                  : palette.surface,
              border: Border(bottom: BorderSide(color: palette.outlineVariant)),
            ),
            child: LingPeriodNav(
              label: '${_calendarMonth.year} 年 ${_calendarMonth.month} 月',
              subtitle: '情绪类型决定色系 · 情绪分决定明度',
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
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(palette.space(2)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 13, 12, 8),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      border: Border.all(color: palette.outline),
                      borderRadius: BorderRadius.circular(palette.cardRadius),
                      boxShadow: palette.elevation,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (final (index, label) in const [
                              '一',
                              '二',
                              '三',
                              '四',
                              '五',
                              '六',
                              '日',
                            ].indexed) ...[
                              if (index > 0) const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  label,
                                  key: ValueKey('calendar-weekday-$index'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: palette.numberFont,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: palette.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        GridView.count(
                          key: const ValueKey('calendar-month-grid'),
                          crossAxisCount: 7,
                          crossAxisSpacing: 5,
                          mainAxisSpacing: 5,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (var index = 0; index < firstWeekday; index++)
                              SizedBox.shrink(
                                key: ValueKey('calendar-leading-$index'),
                              ),
                            for (var date = 1; date <= count; date++)
                              dateCell(date),
                            for (
                              var index = 0;
                              index < (7 - (firstWeekday + count) % 7) % 7;
                              index++
                            )
                              SizedBox.shrink(
                                key: ValueKey('calendar-trailing-$index'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    key: const ValueKey('calendar-legend-section'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.surfaceContainerLow,
                      border: Border.all(color: palette.outline),
                      borderRadius: BorderRadius.circular(palette.cardRadius),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '色系图例 · 6 系 / 30 情绪',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 11,
                          runSpacing: 6,
                          children: [
                            for (final entry in emotionFamilies.entries)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    key: ValueKey(
                                      'calendar-legend-ramp-${entry.key.name}',
                                    ),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (final tone
                                          in _calendarTones[entry.key]!)
                                        Container(
                                          width: 13,
                                          height: 11,
                                          color: tone,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    entry.value.$2,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: palette.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 11,
                                  height: 11,
                                  color: palette.emotionNeutral,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '待评估',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: palette.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => setState(() => _legend = true),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.chevron_right, size: 14),
                          label: const Text('查看完整映射表'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    key: const ValueKey('calendar-brightness-section'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.surfaceContainerLow,
                      border: Border.all(color: palette.outline),
                      borderRadius: BorderRadius.circular(palette.cardRadius),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '明度 4 档',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Column(
                          key: const ValueKey('calendar-brightness-scale'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (index, label) in const [
                              '76-100',
                              '51-75',
                              '26-50',
                              '0-25',
                            ].indexed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 15,
                                      decoration: BoxDecoration(
                                        color:
                                            _calendarTones[core
                                                .EmotionColorFamily
                                                .WARM_YELLOW]![3 - index],
                                        borderRadius: BorderRadius.circular(
                                          palette.isColorField ? 0 : 3,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    SizedBox(
                                      width: 52,
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          fontFamily: palette.numberFont,
                                          fontSize: 11,
                                          fontWeight: palette.numberWeight,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      const ['最鲜艳', '中高', '中低', '最灰暗'][index],
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: palette.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '以暖黄系为例。颜色越鲜艳明亮代表情绪越好，越灰暗代表越差。',
                          style: TextStyle(
                            fontSize: 11.5,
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

  Widget _emotionKeyPage(LingPalette palette) {
    return Column(
      key: const ValueKey('emotion-key-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LingAppBarLarge(
          title: '情绪色系',
          subtitle: '6 色系 · 30 种情绪 · 4 档明度',
          leading: IconButton(
            tooltip: '返回情绪日历',
            onPressed: () => setState(() => _legend = false),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final entry in emotionFamilies.entries)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: palette.outlineVariant),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          palette.isColorField ? 0 : 5,
                        ),
                        child: Row(
                          key: ValueKey('emotion-key-ramp-${entry.key.name}'),
                          children: [
                            for (final tier in const [3, 2, 1, 0])
                              Container(
                                width: 17,
                                height: 34,
                                color: _calendarTones[entry.key]![tier],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.value.$2,
                              style: TextStyle(
                                fontFamily: palette.displayFont,
                                fontSize: 13,
                                fontWeight: palette.displayWeight,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              core.EmotionService.familyOf.entries
                                  .where((item) => item.value == entry.key)
                                  .map((item) => item.key.label)
                                  .join(' · '),
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${core.EmotionService.familyOf.values.where((family) => family == entry.key).length} 种 · H ${_calendarHue[entry.key]}',
                              style: TextStyle(
                                fontFamily: palette.numberFont,
                                fontSize: 9,
                                color: palette.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    CustomPaint(
                      key: const ValueKey('emotion-key-neutral-outline'),
                      foregroundPainter: _CalendarDashedOutline(
                        palette.outlineVariant,
                        palette.isColorField ? 0 : 5,
                      ),
                      child: Container(
                        width: 68,
                        height: 34,
                        decoration: BoxDecoration(
                          color: palette.emotionNeutral,
                          borderRadius: BorderRadius.circular(
                            palette.isColorField ? 0 : 5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '中性灰',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text('待评估', style: TextStyle(fontSize: 11)),
                        Text(
                          '不参与色系统计',
                          style: TextStyle(
                            fontSize: 9,
                            color: palette.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '色相表情绪类型，明度与饱和度表情绪分。同类型情绪同色系。左侧色带从左到右对应 76-100 / 51-75 / 26-50 / 0-25 四档。',
                style: TextStyle(
                  fontSize: 11.5,
                  color: palette.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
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

class _CalendarDashedOutline extends CustomPainter {
  const _CalendarDashedOutline(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 7) {
        canvas.drawPath(
          metric.extractPath(start, (start + 4).clamp(0, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CalendarDashedOutline old) =>
      old.color != color || old.radius != radius;
}
