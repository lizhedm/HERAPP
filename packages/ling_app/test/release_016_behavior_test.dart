import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/timeline_page.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/settings/visibility.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('时间线无纪念日和备注时仍标出今天', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelinePage(
            days: const [],
            anniversaries: const [],
            today: DateTime(2026, 12, 2),
            contentHidden: false,
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('timeline-today')), findsOneWidget);
    expect(find.text('今天'), findsOneWidget);
  });

  testWidgets('可见时点击设置入口先确认隐藏，取消不改变状态', (tester) async {
    final visibility = ContentVisibility();
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: SettingsPage(
          theme: core.Theme.PAPER_CALENDAR,
          onTheme: (_) {},
          syncedDays: 0,
          visibility: visibility,
        ),
      ),
    );
    final entry = find.byKey(const ValueKey('settings-visibility'));
    await tester.scrollUntilVisible(entry, 150);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('隐藏聊天记录？'), findsOneWidget);
    expect(visibility.hidden, isFalse);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(visibility.hidden, isFalse);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认隐藏'));
    await tester.pumpAndSettle();
    expect(visibility.hidden, isTrue);
    expect(find.byKey(const ValueKey('visibility-check')), findsNothing);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('visibility-check')), findsOneWidget);
    expect(visibility.hidden, isTrue);
  });

  test('天气图标的分数口径是加权天气分而不是总分', () {
    const day = DayRecord(
      date: '2026-12-02',
      synced: true,
      messageCount: 20,
      status: core.EvaluationStatus.SUCCESS,
      overallScore: 87,
      emotionScore: 70,
      intimacyScore: 70,
      balance: 70,
    );
    expect(day.weatherScore(), 77);
    expect(
      day.weather(const core.WeatherService()),
      core.WeatherType.PARTLY_CLOUDY,
    );
    expect(core.WeatherService.byBand(87), core.WeatherType.SUNNY);
  });

  testWidgets('时间墙天气提示明确显示天气综合分', (tester) async {
    const day = DayRecord(
      date: '2026-12-01',
      synced: true,
      messageCount: 20,
      status: core.EvaluationStatus.SUCCESS,
      overallScore: 87,
      emotionScore: 70,
      intimacyScore: 70,
      balance: 70,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: DayCard(
                record: day,
                face: core.CardState.COVER,
                onToggle: () {},
                onOpen: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('多云 · 天气综合分 77'), findsOneWidget);
  });
}
