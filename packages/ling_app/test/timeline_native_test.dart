import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/memory_page.dart';
import 'package:ling_app/memory/anniversary_editor.dart';
import 'package:ling_app/memory/anniversary_data.dart';
import 'package:ling_app/timewall/month_view.dart';
import 'package:ling_app/timewall/year_view.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('回忆默认展示时间线，同日备注与纪念日同组显示', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MemoryPage(
            days: const [
              DayRecord(
                date: '2026-12-01',
                synced: true,
                messageCount: 1,
                note: '一起散步',
              ),
            ],
            anniversaries: const [
              core.Anniversary(id: 'a', name: '相识', targetDate: '2026-12-01'),
            ],
            today: DateTime(2026, 12, 1),
          ),
        ),
      ),
    );
    expect(find.text('时间线'), findsOneWidget);
    expect(find.text('管理纪念日'), findsOneWidget);
    expect(find.text('一起散步'), findsOneWidget);
    expect(find.text('相识'), findsOneWidget);
  });

  testWidgets('时间线与高光切换后保留时间线滚动位置', (tester) async {
    final days = [
      for (var i = 1; i <= 25; i++)
        DayRecord(
          date: '2026-11-${i.toString().padLeft(2, '0')}',
          synced: true,
          messageCount: 1,
          note: '第 $i 天',
        ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MemoryPage(days: days)),
      ),
    );
    await tester.drag(
      find.byKey(const PageStorageKey('timeline-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    final before = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(const PageStorageKey('timeline-list')),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('时间线'));
    await tester.pumpAndSettle();
    final after = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byKey(const PageStorageKey('timeline-list')),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;
    expect(before, greaterThan(0));
    expect(after, before);
  });

  testWidgets('月卡片默认倒序，纪念日标签在无消息日仍可见', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthView(
            year: 2026,
            month: 12,
            days: const [
              DayRecord(date: '2026-12-01', synced: true, messageCount: 0),
              DayRecord(date: '2026-12-02', synced: true, messageCount: 1),
            ],
            anniversaries: const [
              core.Anniversary(id: 'a', name: '相识', targetDate: '2026-12-01'),
            ],
            today: DateTime(2026, 12, 2),
            descending: true,
            onOrderChanged: (_) {},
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
      tester.getTopLeft(find.byKey(const ValueKey('day-2026-12-02'))).dx,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('day-2026-12-01'))).dx,
      ),
    );
    expect(find.text('相识'), findsOneWidget);
    expect(find.text('今天'), findsOneWidget);
  });

  testWidgets('新增纪念日可在农历选择弹窗换算日期并保存', (tester) async {
    core.Anniversary? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: AnniversaryEditor(
          today: DateTime(2026, 2, 17),
          onSave: (item) async {
            saved = item;
            return item;
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, '春节');
    await tester.tap(find.text('选择日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('农历'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(saved?.calendar, core.CalendarSystem.LUNAR);
    expect(saved?.targetDate, '2026-02-17');
  });

  testWidgets('农历月份导航包含闰月', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnniversaryDatePicker(
            initial: AnniversaryCalendar.toSolar(2025, 6, 1),
            calendar: core.CalendarSystem.LUNAR,
          ),
        ),
      ),
    );
    expect(find.text('2025 年'), findsOneWidget);
    expect(find.text('6 月'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    expect(find.text('2025 年'), findsOneWidget);
    expect(find.text('闰6 月'), findsOneWidget);
  });

  testWidgets('纪念日公历可点击年月快速滚动并保留有效日', (tester) async {
    ({DateTime date, core.CalendarSystem calendar})? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => selected =
                  await showDialog<
                    ({DateTime date, core.CalendarSystem calendar})
                  >(
                    context: context,
                    builder: (_) => AnniversaryDatePicker(
                      initial: DateTime(2026, 1, 31),
                      calendar: core.CalendarSystem.GREGORIAN,
                    ),
                  ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('anniversary-year')));
    await tester.pumpAndSettle();
    expect(find.text('选择年份'), findsOneWidget);
    (tester
                .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
                .controller
            as FixedExtentScrollController)
        .jumpToItem(128);
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('anniversary-month')));
    await tester.pumpAndSettle();
    expect(find.text('选择月份'), findsOneWidget);
    (tester
                .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
                .controller
            as FixedExtentScrollController)
        .jumpToItem(1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(selected?.date, DateTime(2028, 2, 29));
  });

  testWidgets('纪念日农历月份滚轮包含闰月且跨年回退常规月', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnniversaryDatePicker(
            initial: AnniversaryCalendar.toSolar(2025, 6, 1),
            calendar: core.CalendarSystem.LUNAR,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('anniversary-month')));
    await tester.pumpAndSettle();
    final wheel = tester.widget<ListWheelScrollView>(
      find.byType(ListWheelScrollView),
    );
    (wheel.controller as FixedExtentScrollController).jumpToItem(6);
    await tester.pumpAndSettle();
    expect(find.text('闰6 月'), findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.text('闰6 月'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('anniversary-year')));
    await tester.pumpAndSettle();
    (tester
                .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
                .controller
            as FixedExtentScrollController)
        .jumpToItem(126);
    await tester.pumpAndSettle();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.text('2026 年'), findsOneWidget);
    expect(find.text('6 月'), findsOneWidget);
  });

  testWidgets('公历选日后切到农历仍指向所选的同一天', (tester) async {
    ({DateTime date, core.CalendarSystem calendar})? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                selected =
                    await showDialog<
                      ({DateTime date, core.CalendarSystem calendar})
                    >(
                      context: context,
                      builder: (_) => AnniversaryDatePicker(
                        initial: DateTime(2026, 12, 1),
                        calendar: core.CalendarSystem.GREGORIAN,
                      ),
                    );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('13'));
    await tester.tap(find.text('农历'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(selected?.date, DateTime(2026, 12, 13));
  });

  testWidgets('年视图和月份选择页呈现设计稿标题', (tester) async {
    const day = DayRecord(date: '2026-03-01', synced: true, messageCount: 1);
    await tester.pumpWidget(
      MaterialApp(
        home: TimeWall(days: const [day], theme: core.Theme.PAPER_CALENDAR),
      ),
    );
    expect(find.text('时间墙'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('year-card-2026')));
    await tester.pumpAndSettle();
    expect(find.text('选择月份'), findsOneWidget);
    expect(find.text('2026 年'), findsOneWidget);
  });

  testWidgets('无数据时间墙保留页面标题', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const TimeWall(days: [], theme: core.Theme.PAPER_CALENDAR),
      ),
    );
    expect(find.text('时间墙'), findsOneWidget);
    expect(find.byKey(const ValueKey('year-empty')), findsOneWidget);
  });

  testWidgets('月视图读取并保存本机排序偏好', (tester) async {
    SharedPreferences.setMockInitialValues({'timewall.descending': false});
    await tester.pumpWidget(
      MaterialApp(
        home: TimeWall(
          days: const [
            DayRecord(date: '2026-03-01', synced: true, messageCount: 1),
            DayRecord(date: '2026-03-02', synced: true, messageCount: 1),
          ],
          theme: core.Theme.PAPER_CALENDAR,
          initialRoute: const TimeWallRoute.month(2026, 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('day-2026-03-01'))).dx,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('day-2026-03-02'))).dx,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('month-sort-toggle')));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getBool('timewall.descending'),
      true,
    );
  });

  testWidgets('当天尚未出现在清单时仍有仅支持备注收藏的卡片', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final today = DateTime.now();
    final key = today.toIso8601String().substring(0, 10);
    await tester.pumpWidget(
      MaterialApp(
        home: TimeWall(
          days: const [],
          theme: core.Theme.PAPER_CALENDAR,
          initialRoute: TimeWallRoute.month(today.year, today.month),
        ),
      ),
    );
    expect(find.text('今天'), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('day-grid')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('day-card-$key-today')),
        matching: find.byKey(const ValueKey('detail-arrow')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('收藏这一天'), findsOneWidget);
    expect(find.text('添加备注'), findsOneWidget);
    expect(find.text('编辑总结'), findsNothing);
  });

  testWidgets('当前月尚无记录时月份宫格仍可进入当天卡片', (tester) async {
    final today = DateTime.now();
    int? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MonthPickerPage(
            year: today.year,
            months: const TimeWallAggregator().monthsOf(today.year, const []),
            today: today,
            onOpenMonth: (month) => opened = month,
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('month-cell-${today.month}')),
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(ValueKey('month-cell-${today.month}')));
    expect(opened, today.month);
  });
}
