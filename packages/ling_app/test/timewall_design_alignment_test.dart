import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/month_view.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/timewall/year_view.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  const record = DayRecord(
    date: '2026-03-03',
    synced: true,
    messageCount: 8,
    status: core.EvaluationStatus.SUCCESS,
    overallScore: 90,
    intimacyScore: 82,
    emotionScore: 80,
    emotionType: core.EmotionType.HAPPY,
  );

  testWidgets('封面日期和天气位于上沿，封面不叠加分数条', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record,
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );

    final card = tester.getRect(
      find.byKey(const ValueKey('day-card-2026-03-03-cover')),
    );
    final date = tester.getRect(find.byKey(const ValueKey('cover-date-chip')));
    final weather = tester.getRect(
      find.byKey(const ValueKey('cover-weather-chip')),
    );

    expect(card.height / card.width, closeTo(1.62, 0.01));
    expect(date.top - card.top, lessThan(20));
    expect(weather.top - card.top, lessThan(20));
    expect(date.right, lessThan(weather.left));
    expect(find.byKey(const ValueKey('cover-info-bar')), findsNothing);
    expect(find.byKey(const ValueKey('weather-score')), findsNothing);
    expect(find.byKey(const ValueKey('cover-texture')), findsOneWidget);
  });

  testWidgets('无图片封面保留设计稿的对角辅助线', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record,
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey('cover-placeholder-guide')),
      findsOneWidget,
    );
  });

  testWidgets('月视图两列卡片使用设计稿的边距与长宽比', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MonthView(
            year: 2026,
            month: 3,
            days: const [record],
            summary: PeriodSummary.empty,
            states: MonthCardStates(core.CardState.COVER),
            onToggle: (_) {},
            onOpenDay: (_) {},
            onPreviousMonth: () {},
            onNextMonth: () {},
            onOpenMonthPicker: () {},
          ),
        ),
      ),
    );

    final grid = tester.widget<GridView>(
      find.byKey(const ValueKey('day-grid')),
    );
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(
      grid.padding,
      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
    expect(delegate.crossAxisCount, 2);
    expect(delegate.crossAxisSpacing, 11);
    expect(delegate.childAspectRatio, closeTo(1 / 1.62, 0.001));
  });

  testWidgets('窄屏月摘要完整显示四项统计', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MonthView(
            year: 2026,
            month: 3,
            days: const [record],
            summary: const PeriodSummary(
              recordedDays: 28,
              evaluatedDays: 25,
              averageOverall: 91,
              averageIntimacy: 82,
              weather: core.WeatherType.SUNNY,
              weatherScore: 90,
            ),
            states: MonthCardStates(core.CardState.COVER),
            onToggle: (_) {},
            onOpenDay: (_) {},
            onPreviousMonth: () {},
            onNextMonth: () {},
            onOpenMonthPicker: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('month-recorded')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('纸月历封面留纸边，状态标记位于左下', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record.copyWith(highlight: true),
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );

    final card = tester.getRect(
      find.byKey(const ValueKey('day-card-2026-03-03-cover')),
    );
    final art = tester.getRect(find.byKey(const ValueKey('cover-placeholder')));
    final mark = tester.getRect(find.byKey(const ValueKey('mark-row')));

    expect(art.left - card.left, closeTo(5, 1));
    expect(art.top - card.top, closeTo(5, 1));
    expect(mark.left - card.left, lessThan(20));
    expect(card.bottom - mark.bottom, lessThan(20));
    expect(
      mark.right,
      lessThan(tester.getRect(find.byKey(const ValueKey('detail-arrow'))).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('总结态完整显示 120 字且不与详情按钮重叠', (tester) async {
    final summary = '今天我们认真聊了未来的旅行计划，也分享了工作中的小进展。' * 4 + '我们一起慢慢走。';
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record.copyWith(userSummary: summary),
                face: core.CardState.SUMMARY,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );

    final body = find.byKey(const ValueKey('summary-text'));
    final text = tester.widget<Text>(body);
    final visible = tester.getSize(body);
    final full = TextPainter(
      text: TextSpan(text: summary, style: text.style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: visible.width);
    expect(visible.height, greaterThanOrEqualTo(full.height - 1));
    expect(
      tester.getRect(body).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const ValueKey('detail-arrow'))).top,
      ),
    );
    full.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('长总结与多条纪念日标签各占一行且互不遮挡', (tester) async {
    final summary = '今天我们认真聊了未来的旅行计划，也分享了工作中的小进展。' * 4 + '我们一起慢慢走。';
    const anniversaries = [
      core.Anniversary(
        id: 'a',
        name: '甲',
        targetDate: '2026-03-03',
        createdAt: 1,
      ),
      core.Anniversary(
        id: 'b',
        name: '乙',
        targetDate: '2026-03-03',
        createdAt: 2,
      ),
      core.Anniversary(
        id: 'c',
        name: '丙',
        targetDate: '2026-03-03',
        createdAt: 3,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record.copyWith(userSummary: summary),
                face: core.CardState.SUMMARY,
                anniversaries: anniversaries,
                allAnniversaries: anniversaries,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );

    final body = find.byKey(const ValueKey('summary-text'));
    final text = tester.widget<Text>(body);
    final visible = tester.getSize(body);
    final full = TextPainter(
      text: TextSpan(text: summary, style: text.style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: visible.width);
    final tags = tester.getRect(find.byKey(const ValueKey('anniversary-tags')));
    expect(visible.height, greaterThanOrEqualTo(full.height - 1));
    expect(tester.getRect(body).bottom, lessThanOrEqualTo(tags.top));
    expect(tags.height, lessThan(24));
    full.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 像素月视图中的 120 字总结完整显示', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final summary = '今天我们认真聊了未来的旅行计划，也分享了工作中的小进展。' * 4 + '我们一起慢慢走。';
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MonthView(
            year: 2026,
            month: 3,
            days: [record.copyWith(userSummary: summary)],
            summary: PeriodSummary.empty,
            states: MonthCardStates(core.CardState.SUMMARY),
            onToggle: (_) {},
            onOpenDay: (_) {},
            onPreviousMonth: () {},
            onNextMonth: () {},
            onOpenMonthPicker: () {},
          ),
        ),
      ),
    );

    final body = find.byKey(const ValueKey('summary-text'));
    final text = tester.widget<Text>(body);
    final visible = tester.getSize(body);
    final full = TextPainter(
      text: TextSpan(text: summary, style: text.style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: visible.width);
    expect(visible.height, greaterThanOrEqualTo(full.height - 1));
    full.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('月视图顶部展示四项状态计数与封面等级图例', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MonthView(
            year: 2026,
            month: 3,
            days: [record.copyWith(highlight: true)],
            summary: const PeriodSummary(
              recordedDays: 1,
              evaluatedDays: 1,
              averageOverall: 90,
              averageIntimacy: 82,
              weather: core.WeatherType.SUNNY,
              weatherScore: 90,
            ),
            states: MonthCardStates(core.CardState.COVER),
            onToggle: (_) {},
            onOpenDay: (_) {},
            onPreviousMonth: () {},
            onNextMonth: () {},
            onOpenMonthPicker: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('month-recorded')), findsOneWidget);
    expect(find.byKey(const ValueKey('month-evaluated')), findsOneWidget);
    expect(find.byKey(const ValueKey('month-highlight-count')), findsOneWidget);
    expect(find.byKey(const ValueKey('month-pending-count')), findsOneWidget);
    expect(find.byKey(const ValueKey('wall-legend')), findsOneWidget);
  });

  testWidgets('总结态标注已编辑来源', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record.copyWith(userSummary: '我们一起记录今天。'),
                face: core.CardState.SUMMARY,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('summary-source')), findsOneWidget);
    expect(find.text('已编辑'), findsOneWidget);
  });

  testWidgets('月份选择页先展示年份导航与记录摘要', (tester) async {
    final months = List.generate(
      12,
      (index) => MonthCell(
        year: 2026,
        month: index + 1,
        recordedDays: index == 2 ? 3 : 0,
        evaluatedDays: index == 2 ? 2 : 0,
        averageOverall: index == 2 ? 90 : null,
        weather: index == 2 ? core.WeatherType.SUNNY : core.WeatherType.PENDING,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MonthPickerPage(
            year: 2026,
            months: months,
            onOpenMonth: (_) {},
            onBack: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('picker-year-nav')), findsOneWidget);
    expect(find.text('有记录 1 个月 · 共 3 天'), findsOneWidget);
    expect(find.text('点击有记录的月份进入月视图'), findsOneWidget);
  });

  testWidgets('详情箭头视觉为 28 像素且保留 44 像素点击区', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record,
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('detail-arrow'))).width,
      44,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('detail-arrow-disc'))).width,
      28,
    );
    final card = tester.widget<Material>(
      find.byKey(const ValueKey('day-card-2026-03-03-cover')),
    );
    expect(
      (card.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(paperCalendar.cardRadius * .72),
    );
  });

  testWidgets('当天卡以日期徽标和进行中文案呈现', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: record,
                isToday: true,
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('today-badge')), findsOneWidget);
    expect(find.text('今天正在进行中'), findsOneWidget);
    expect(find.byKey(const ValueKey('cover-face')), findsNothing);
  });

  testWidgets('未同步卡片日期与状态位于卡片中心', (tester) async {
    const unsynced = DayRecord(
      date: '2026-03-03',
      synced: false,
      messageCount: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: DayCard(
                record: unsynced,
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    final card = tester.getRect(
      find.byKey(const ValueKey('day-card-2026-03-03-unsynced')),
    );
    final day = tester.getRect(find.text('3'));
    expect((day.center.dy - card.center.dy).abs(), lessThan(30));
    expect(find.text('未同步'), findsOneWidget);
    expect(
      tester
          .widget<Opacity>(
            find.descendant(
              of: find.byType(DayCard),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      .7,
    );
    expect(find.byKey(const ValueKey('unsynced-outline')), findsOneWidget);
  });

  testWidgets('封面等级图例使用设计稿 L1 到 L5 色阶', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MonthView(
            year: 2026,
            month: 3,
            days: const [record],
            summary: PeriodSummary.empty,
            states: MonthCardStates(core.CardState.COVER),
            onToggle: (_) {},
            onOpenDay: (_) {},
            onPreviousMonth: () {},
            onNextMonth: () {},
            onOpenMonthPicker: () {},
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<Container>(find.byKey(const ValueKey('wall-level-1')))
          .color,
      const Color(0xFF7E654B),
    );
    expect(
      tester
          .widget<Container>(find.byKey(const ValueKey('wall-level-5')))
          .color,
      const Color(0xFFF4A84E),
    );
  });
}
