import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/marks.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/trend/trend_page.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

DayRecord day(
  int date,
  int score, {
  core.EvaluationStatus status = core.EvaluationStatus.SUCCESS,
}) => DayRecord(
  date: '2026-03-${date.toString().padLeft(2, '0')}',
  synced: true,
  messageCount: 12,
  status: status,
  overallScore: 82,
  intimacyScore: 78,
  emotionScore: score,
  emotionType: core.EmotionType.HAPPY,
);

Color cellColor(WidgetTester tester, int date) {
  final cell = tester.widget<Container>(
    find.byKey(
      ValueKey('emotion-cell-2026-03-${date.toString().padLeft(2, '0')}'),
    ),
  );
  return (cell.decoration! as BoxDecoration).color!;
}

void main() {
  testWidgets('无数据时保留曲线与日历 Tab', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const Scaffold(body: TrendPage(days: [])),
      ),
    );
    expect(find.byKey(const ValueKey('trend-tab-曲线')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('trend-tab-情绪日历')), findsOneWidget);
    expect(find.byKey(const ValueKey('trend-empty')), findsOneWidget);
  });

  testWidgets('日历使用设计稿四档实色与对应文字颜色', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendPage(
            days: [day(1, 10), day(2, 40), day(3, 60), day(4, 90)],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();

    expect(
      [for (var date = 1; date <= 4; date++) cellColor(tester, date)],
      const [
        Color(0xFF5D5233),
        Color(0xFF806B30),
        Color(0xFFB5963E),
        Color(0xFFDEB63B),
      ],
    );
    final darkCell = find.byKey(const ValueKey('emotion-cell-2026-03-01'));
    final brightCell = find.byKey(const ValueKey('emotion-cell-2026-03-04'));
    expect(
      tester
          .widget<Text>(find.descendant(of: darkCell, matching: find.text('1')))
          .style!
          .color,
      const Color(0xFFFCFCFC),
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(of: brightCell, matching: find.text('4')),
          )
          .style!
          .color,
      const Color(0xFF1B150F),
    );
    final weather = tester.widget<WeatherIcon>(
      find.descendant(of: darkCell, matching: find.byType(WeatherIcon)),
    );
    expect(weather.size, 12);
  });

  testWidgets('整月保留首尾空格且日期和天气上下排列', (tester) async {
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: Scaffold(
          body: TrendPage(
            days: [
              day(1, 80),
              day(30, 80, status: core.EvaluationStatus.PENDING),
            ],
            onOpenDay: (date) => opened = date,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();

    final grid = tester.widget<GridView>(
      find.byKey(const ValueKey('calendar-month-grid')),
    );
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 7);
    expect(delegate.crossAxisSpacing, 5);
    expect(delegate.mainAxisSpacing, 5);
    final weekday = find.byKey(const ValueKey('calendar-weekday-0'));
    expect(weekday, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-month-grid')),
        matching: weekday,
      ),
      findsNothing,
    );
    expect(
      tester.getRect(weekday).bottom <=
          tester.getRect(find.byKey(const ValueKey('calendar-month-grid'))).top,
      isTrue,
    );
    expect(find.byKey(const ValueKey('calendar-leading-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-trailing-4')), findsOneWidget);
    expect(cellColor(tester, 30), frostedGlass.emotionNeutral);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-day-2')),
        matching: find.byType(WeatherIcon),
      ),
      findsNothing,
    );
    final dateLabel = tester.getRect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-day-1')),
        matching: find.text('1'),
      ),
    );
    final weatherIcon = tester.getRect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-day-1')),
        matching: find.byType(WeatherIcon),
      ),
    );
    expect(dateLabel.bottom <= weatherIcon.top, isTrue);
    await tester.tap(find.byKey(const ValueKey('calendar-day-1')));
    expect(opened, '2026-03-01');
  });

  testWidgets('色域主题日格使用直角与边框，月份说明独立于滚动内容', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.COLOR_FIELD),
        home: Scaffold(body: TrendPage(days: [day(1, 90)])),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();

    final cell = tester.widget<Container>(
      find.byKey(const ValueKey('emotion-cell-2026-03-01')),
    );
    final decoration = cell.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.zero);
    expect((decoration.border! as Border).top.color, colorField.outline);
    expect(find.text('情绪类型决定色系 · 情绪分决定明度'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('情绪类型决定色系 · 情绪分决定明度')).style!.fontSize,
      10,
    );
    expect(find.byKey(const ValueKey('calendar-period-band')), findsOneWidget);
  });

  testWidgets('图例展示六组四色色阶、待评估和明度四档', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.COLOR_FIELD),
        home: Scaffold(body: TrendPage(days: [day(1, 90)])),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('calendar-legend-ramp-WARM_YELLOW')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('calendar-legend-ramp-GRAY_BROWN')),
      findsOneWidget,
    );
    expect(find.text('待评估'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('calendar-brightness-scale')),
      findsOneWidget,
    );
    expect(find.text('76-100'), findsOneWidget);
    expect(find.text('0-25'), findsOneWidget);
    expect(find.text('最鲜艳'), findsOneWidget);
    expect(find.text('最灰暗'), findsOneWidget);
    final legend = tester.widget<Container>(
      find.byKey(const ValueKey('calendar-legend-section')),
    );
    final brightness = tester.widget<Container>(
      find.byKey(const ValueKey('calendar-brightness-section')),
    );
    expect(
      (legend.decoration! as BoxDecoration).color,
      colorField.surfaceContainerLow,
    );
    expect(
      (brightness.decoration! as BoxDecoration).color,
      colorField.surfaceContainerLow,
    );
    final rampSwatch = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const ValueKey('calendar-legend-ramp-WARM_YELLOW')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(rampSwatch.constraints!.maxWidth, 13);
    expect(rampSwatch.constraints!.maxHeight, 11);
    await tester.ensureVisible(find.text('查看完整映射表'));
    await tester.tap(find.text('查看完整映射表'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('emotion-key-page')), findsOneWidget);
    expect(find.text('暖黄系'), findsOneWidget);
    final keyRamp = find.byKey(const ValueKey('emotion-key-ramp-WARM_YELLOW'));
    final firstTone = tester.widget<Container>(
      find.descendant(of: keyRamp, matching: find.byType(Container)).first,
    );
    expect(firstTone.color, const Color(0xFFDEB63B));
    await tester.scrollUntilVisible(
      find.text('中性灰'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('中性灰'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('emotion-key-neutral-outline')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('返回情绪日历'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('emotion-calendar')), findsOneWidget);
  });
}
