import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/memory_page.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/trend/trend_data.dart';
import 'package:ling_app/trend/trend_chart.dart';
import 'package:ling_app/trend/trend_page.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

DayRecord scored(String date, int overall, int emotion, int intimacy) =>
    DayRecord(
      date: date,
      synced: true,
      messageCount: 8,
      status: core.EvaluationStatus.SUCCESS,
      overallScore: overall,
      emotionScore: emotion,
      intimacyScore: intimacy,
      emotionType: core.EmotionType.HAPPY,
    );

void main() {
  test('趋势周/月/年分别补齐 7 天、整月和 12 个月点位', () {
    final days = [
      const DayRecord(
        date: '2026-11-02',
        synced: true,
        messageCount: 1,
        status: core.EvaluationStatus.SUCCESS,
        overallScore: 80,
      ),
      const DayRecord(
        date: '2026-11-04',
        synced: true,
        messageCount: 1,
        status: core.EvaluationStatus.SUCCESS,
        overallScore: 90,
      ),
      const DayRecord(
        date: '2026-12-01',
        synced: true,
        messageCount: 1,
        status: core.EvaluationStatus.SUCCESS,
        overallScore: 70,
      ),
    ];
    const series = TrendSeries();
    expect(
      series
          .points(
            days,
            core.TrendMetric.OVERALL_SCORE,
            core.TrendGranularity.WEEK,
            periodStart: '2026-11-02',
            periodEnd: '2026-11-08',
          )
          .length,
      7,
    );
    expect(
      series
          .points(
            days,
            core.TrendMetric.OVERALL_SCORE,
            core.TrendGranularity.MONTH,
            periodStart: '2026-11-01',
            periodEnd: '2026-11-30',
          )
          .length,
      30,
    );
    expect(
      series
          .points(
            days,
            core.TrendMetric.OVERALL_SCORE,
            core.TrendGranularity.YEAR,
            periodStart: '2026-01-01',
            periodEnd: '2026-12-31',
          )
          .length,
      12,
    );
  });
  test('月粒度按整月每天显示，缺分为断开', () {
    const series = TrendSeries();
    final points = series.points(
      [
        scored('2026-11-02', 80, 70, 60),
        scored('2026-11-03', 90, 80, 70),
        scored('2026-11-10', 70, 60, 50),
      ],
      core.TrendMetric.OVERALL_SCORE,
      core.TrendGranularity.MONTH,
    );
    expect(points.length, 30);
    expect(points[1].value, 80);
    expect(points[2].value, 90);
    expect(points[9].value, 70);
    expect(points.first.anchor, '2026-11-01');
  });

  test('沟通比缺失的日期不补零', () {
    const series = TrendSeries();
    final day = scored('2026-11-02', 80, 70, 60);
    final points = series.points(
      [day],
      core.TrendMetric.COMMUNICATION_BALANCE,
      core.TrendGranularity.WEEK,
    );
    expect(points.length, 7);
    expect(points.every((point) => point.value == null), isTrue);
  });

  test('互动统计按日产生数量点，缺日期不补零', () {
    const series = TrendSeries();
    final points = series.points(
      [
        const DayRecord(
          date: '2026-11-02',
          synced: true,
          messageCount: 8,
          interaction: {
            'messageCount': 8,
            'charCount': 216,
            'meCount': 3,
            'taCount': 5,
          },
        ),
      ],
      core.TrendMetric.MESSAGE_COUNT,
      core.TrendGranularity.WEEK,
      periodStart: '2026-11-02',
      periodEnd: '2026-11-08',
    );
    expect(points.map((point) => point.value), [
      8,
      null,
      null,
      null,
      null,
      null,
      null,
    ]);
  });

  test('年维度互动数量按月求和，最长对话取最大值', () {
    const days = [
      DayRecord(
        date: '2026-11-02',
        synced: true,
        messageCount: 8,
        interaction: {'messageCount': 8, 'longestSegmentLength': 5},
      ),
      DayRecord(
        date: '2026-11-03',
        synced: true,
        messageCount: 12,
        interaction: {'messageCount': 12, 'longestSegmentLength': 7},
      ),
    ];
    const series = TrendSeries();
    final count = series.points(
      days,
      core.TrendMetric.MESSAGE_COUNT,
      core.TrendGranularity.YEAR,
      periodStart: '2026-01-01',
    );
    final longest = series.points(
      days,
      core.TrendMetric.LONGEST_SEGMENT,
      core.TrendGranularity.YEAR,
      periodStart: '2026-01-01',
    );
    expect(count[10].value, 20);
    expect(longest[10].value, 7);
    expect(count[9].value, isNull);
  });

  test('TA 视角的我的消息条数对应原始 ta', () {
    const series = TrendSeries(perspective: 'ta');
    const day = DayRecord(
      date: '2026-11-02',
      synced: true,
      messageCount: 8,
      interaction: {'meCount': 3, 'taCount': 5},
    );
    expect(series.valueOf(day, core.TrendMetric.ME_COUNT), 5);
    expect(series.valueOf(day, core.TrendMetric.TA_COUNT), 3);
  });

  testWidgets('趋势可以同时选择多条指标曲线', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendPage(days: [scored('2026-11-02', 80, 70, 60)]),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('score-metric-INTIMACY_SCORE')));
    await tester.pump();
    final charts = tester
        .widgetList<TrendChart>(find.byType(TrendChart))
        .toList();
    expect(charts, hasLength(2));
    expect(charts.first.series, hasLength(2));
    expect(charts.last.series, hasLength(1));
  });

  testWidgets('评分与互动数量使用各自纵轴', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendPage(
            days: [
              const DayRecord(
                date: '2026-11-02',
                synced: true,
                messageCount: 320,
                status: core.EvaluationStatus.SUCCESS,
                overallScore: 80,
                interaction: {'messageCount': 320},
              ),
            ],
          ),
        ),
      ),
    );
    final monthsBack =
        (DateTime.now().year - 2026) * 12 + DateTime.now().month - 11;
    for (var i = 0; i < monthsBack; i++) {
      await tester.tap(find.byKey(const ValueKey('trend-prev')));
      await tester.pump();
    }
    expect(find.byType(TrendChart), findsNWidgets(2));
    expect(
      tester
          .widgetList<TrendChart>(find.byType(TrendChart))
          .map((chart) => chart.series.first[1]),
      [80, 320],
    );
  });

  testWidgets('评分和互动图各自选择指标，不影响另一张图', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const Scaffold(
          body: TrendPage(
            days: [
              DayRecord(
                date: '2026-11-02',
                synced: true,
                messageCount: 320,
                status: core.EvaluationStatus.SUCCESS,
                overallScore: 80,
                intimacyScore: 70,
                interaction: {'messageCount': 320, 'charCount': 1200},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('score-metric-INTIMACY_SCORE')));
    await tester.pump();
    var charts = tester
        .widgetList<TrendChart>(find.byType(TrendChart))
        .toList();
    expect(charts.first.series, hasLength(2));
    expect(charts.last.series, hasLength(1));
    final chars = find.byKey(const ValueKey('interaction-metric-CHAR_COUNT'));
    await tester.ensureVisible(chars);
    await tester.tap(chars);
    await tester.pump();
    charts = tester.widgetList<TrendChart>(find.byType(TrendChart)).toList();
    expect(charts.first.series, hasLength(2));
    expect(charts.last.series, hasLength(2));
  });

  testWidgets('没有评估时趋势页给出空状态', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const Scaffold(body: TrendPage(days: [])),
      ),
    );
    expect(find.byKey(const ValueKey('trend-empty')), findsOneWidget);
    expect(find.text('还没有可用的趋势数据'), findsOneWidget);
  });

  testWidgets('有分数时可切换到情绪日历', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendPage(days: [scored('2026-11-02', 80, 70, 60)]),
        ),
      ),
    );
    final monthsBack =
        (DateTime.now().year - 2026) * 12 + DateTime.now().month - 11;
    for (var i = 0; i < monthsBack; i++) {
      await tester.tap(find.byKey(const ValueKey('trend-prev')));
      await tester.pump();
    }
    expect(find.byType(TrendPointList), findsNothing);
    final chart = find.byType(TrendChart).first;
    final rect = tester.getRect(chart);
    await tester.tapAt(Offset(rect.left + 49, rect.center.dy));
    await tester.pump();
    expect(find.byKey(const ValueKey('trend-chart-detail')), findsOneWidget);
    expect(find.textContaining('80'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('emotion-calendar')), findsOneWidget);
  });

  test('高光按阈值生成并按日期倒序', () {
    final entries = autoHighlights([
      scored('2026-11-01', 92, 90, 90),
      scored('2026-11-03', 60, 60, 60),
      scored('2026-11-02', 86, 72, 50),
    ]);
    expect(entries.map((entry) => entry.day.date).toList(), [
      '2026-11-02',
      '2026-11-01',
    ]);
    expect(entries.first.type, core.HighlightType.HIGH_SCORE);
    expect(entries.last.type, core.HighlightType.OVERALL);
  });

  test('删除自动高光后保留日期并排除该条，手动高光可显示', () {
    final days = [
      const DayRecord(
        date: '2026-11-01',
        synced: true,
        messageCount: 8,
        status: core.EvaluationStatus.SUCCESS,
        overallScore: 95,
        emotionScore: 92,
        intimacyScore: 90,
        autoHighlight: true,
        highlight: false,
      ),
      scored('2026-11-02', 55, 55, 55).copyWith(highlight: true),
    ];
    final entries = autoHighlights(days);
    expect(entries.single.day.date, '2026-11-02');
    expect(entries.single.type, core.HighlightType.OVERALL);
  });

  testWidgets('回忆页可按类型筛选到空', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MemoryPage(days: [scored('2026-11-01', 92, 90, 90)]),
        ),
      ),
    );
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('highlight-2026-11-01')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('highlight-filter-有趣对话')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('memory-no-match')), findsOneWidget);
  });

  testWidgets('设置页切换主题', (tester) async {
    core.Theme? chosen;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: SettingsPage(
            theme: core.Theme.PAPER_CALENDAR,
            syncedDays: 18,
            onTheme: (theme) => chosen = theme,
          ),
        ),
      ),
    );
    expect(find.text('18 天'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-theme')),
      150,
    );
    await tester.tap(find.byKey(const ValueKey('settings-theme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-STAR_MAP')));
    expect(chosen, core.Theme.STAR_MAP);
  });

  testWidgets('设置说明入口进入对应的可复用子页', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: SettingsPage(
            theme: core.Theme.PAPER_CALENDAR,
            syncedDays: 18,
            onTheme: (_) {},
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-显示偏好')),
      300,
    );
    await tester.tap(find.byKey(const ValueKey('settings-显示偏好')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('display-preferences-page')),
      findsOneWidget,
    );
    expect(find.text('默认卡片状态'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-trend-metric')));
    await tester.pumpAndSettle();
    expect(find.text('沟通比'), findsOneWidget);
    await tester.tap(find.text('沟通比'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('曲线叠加显示'), 180);
    expect(find.text('曲线叠加显示'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('日详情互动统计默认展开'), 160);
    expect(find.text('日详情互动统计默认展开'), findsOneWidget);
  });
}
