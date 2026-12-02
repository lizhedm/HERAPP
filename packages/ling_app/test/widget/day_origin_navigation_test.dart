import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/shell/app_shell.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

const day = DayRecord(
  date: '2026-11-12',
  synced: true,
  messageCount: 12,
  status: core.EvaluationStatus.SUCCESS,
  overallScore: 91,
  emotionScore: 82,
  intimacyScore: 85,
  balance: 70,
  note: '一起散步',
  highlight: true,
);

void main() {
  testWidgets('时间线和高光的日详情返回各自的回忆 Tab', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [day], theme: core.Theme.PAPER_CALENDAR),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nav-memory')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('一起散步'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-detail-2026-11-12')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(find.text('一起散步'), findsOneWidget);
    expect(_navSelected(tester, 'memory'), isTrue);

    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('highlight-2026-11-12')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-detail-2026-11-12')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('highlight-2026-11-12')), findsOneWidget);
    expect(_navSelected(tester, 'memory'), isTrue);
  });

  testWidgets('情绪日历的日详情返回趋势日历', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [day], theme: core.Theme.PAPER_CALENDAR),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nav-trend')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('情绪日历'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('calendar-day-12')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-detail-2026-11-12')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-day-12')), findsOneWidget);
    expect(_navSelected(tester, 'trend'), isTrue);
  });

  testWidgets('回忆标题位于 Tab 上方且与趋势标题同样式', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [day], theme: core.Theme.PAPER_CALENDAR),
      ),
    );
    final wallBar = find.widgetWithText(LingAppBarLarge, '时间墙');
    expect(wallBar, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-trend')));
    await tester.pumpAndSettle();
    final trendTitle = tester.widget<Text>(
      find.descendant(
        of: find.widgetWithText(LingAppBarLarge, '趋势'),
        matching: find.text('趋势'),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nav-memory')));
    await tester.pumpAndSettle();
    final memoryTitle = find.descendant(
      of: find.widgetWithText(LingAppBarLarge, '回忆'),
      matching: find.text('回忆'),
    );
    expect(memoryTitle, findsOneWidget);
    expect(
      tester.getTopLeft(memoryTitle).dy,
      lessThan(tester.getTopLeft(find.text('时间线')).dy),
    );
    expect(tester.widget<Text>(memoryTitle).style, trendTitle.style);
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(memoryTitle).dy,
      lessThan(tester.getTopLeft(find.text('时间线')).dy),
    );
  });
}

bool? _navSelected(WidgetTester tester, String section) => tester
    .widget<Semantics>(
      find
          .ancestor(
            of: find.byKey(ValueKey('nav-$section')),
            matching: find.byType(Semantics),
          )
          .first,
    )
    .properties
    .selected;
