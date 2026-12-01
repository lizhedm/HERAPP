import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/timewall/marks.dart';
import 'package:ling_app/trend/trend_chart.dart';
import 'package:ling_app/trend/trend_data.dart';
import 'package:ling_app/trend/trend_page.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

DayRecord _day(String date) => DayRecord(
  date: date,
  synced: true,
  messageCount: 8,
  status: core.EvaluationStatus.SUCCESS,
  overallScore: 87,
  emotionScore: 80,
  intimacyScore: 82,
  emotionType: core.EmotionType.HAPPY,
);

void main() {
  testWidgets('趋势点选读数不覆盖折线绘图区', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: Scaffold(
          body: TrendChart(
            series: const [
              [80, 87, 82],
            ],
            points: const [
              TrendPoint(label: '11/1', value: 80, anchor: '2026-11-01'),
              TrendPoint(label: '11/2', value: 87, anchor: '2026-11-02'),
              TrendPoint(label: '11/3', value: 82, anchor: '2026-11-03'),
            ],
            metricLabels: const ['总分'],
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(TrendChart)));
    await tester.pump();
    expect(find.byKey(const ValueKey('trend-chart-detail')), findsOneWidget);
    final detail = tester.getRect(
      find.byKey(const ValueKey('trend-chart-detail')),
    );
    final plot = tester.getRect(find.byKey(const ValueKey('trend-chart-plot')));
    expect(detail.bottom <= plot.top, isTrue);
  });

  testWidgets('手机多指标读数可查看且不溢出绘图区', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendChart(
            series: const [
              [80, 87],
              [12, 15],
              [24, 27],
              [38, 42],
            ],
            points: const [
              TrendPoint(label: '11/1', value: 80, anchor: '2026-11-01'),
              TrendPoint(label: '11/2', value: 87, anchor: '2026-11-02'),
            ],
            metricLabels: const ['总分', '消息总条数', '主动发起次数', '最长对话条数'],
          ),
        ),
      ),
    );
    await tester.tapAt(
      tester.getCenter(find.byKey(const ValueKey('trend-chart-plot'))),
    );
    await tester.pump();
    final detail = tester.getRect(
      find.byKey(const ValueKey('trend-chart-detail')),
    );
    final plot = tester.getRect(find.byKey(const ValueKey('trend-chart-plot')));
    expect(detail.bottom <= plot.top, isTrue);
    expect(find.byKey(const ValueKey('trend-chart-values')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('trend-chart-detail')),
        matching: find.textContaining('最长对话条数'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('情绪日历按月切换并显示每日天气', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendPage(days: [_day('2026-10-03'), _day('2026-11-02')]),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-day-30')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-day-31')), findsNothing);
    expect(find.byKey(const ValueKey('emotion-cell-2026-10-03')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar-day-2')),
        matching: find.byType(WeatherIcon),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('calendar-prev')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-day-31')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('emotion-cell-2026-10-03')),
      findsOneWidget,
    );
  });

  testWidgets('下拉选择采用应用样式菜单', (tester) async {
    String? selected = 'a';
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: Scaffold(
          body: LingSelect<String>(
            value: selected,
            items: const [
              DropdownMenuItem(value: 'a', child: Text('饮食')),
              DropdownMenuItem(value: 'b', child: Text('旅行')),
            ],
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );
    expect(find.byType(DropdownButton<String>), findsNothing);
    await tester.tap(find.byKey(const ValueKey('ling-select-trigger')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ling-select-menu')), findsOneWidget);
    await tester.tap(find.text('旅行'));
    await tester.pumpAndSettle();
    expect(selected, 'b');
  });

  testWidgets('点击输入框外部收起键盘焦点', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const LingTextInput(),
              const Expanded(child: ColoredBox(color: Colors.white)),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(editable.focusNode.hasFocus, isFalse);
  });

  testWidgets('应用根视图对直接使用的输入框也处理失焦', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LingKeyboardDismiss(
          child: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: focus),
                const Expanded(child: ColoredBox(color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('原生设置首页展示设计稿同步摘要', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: Scaffold(
          body: SettingsPage(
            theme: core.Theme.FROSTED_GLASS,
            onTheme: (_) {},
            syncedDays: 2,
            onSync: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('settings-sync-card')), findsOneWidget);
    expect(find.text('同步状态'), findsOneWidget);
    expect(find.text('已同步'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-theme')), findsOneWidget);
  });

  testWidgets('同步摘要并列显示天数且只在失败时提供查看入口', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: SettingsPage(
            theme: core.Theme.PAPER_CALENDAR,
            onTheme: (_) {},
            syncedDays: 12,
            failedDates: const [
              LingFailedDate(date: '2026-11-03', reason: '网络错误'),
            ],
            lastSync: DateTime(2026, 11, 4, 9, 30),
            onSync: () {},
          ),
        ),
      ),
    );
    final synced = find.byKey(const ValueKey('settings-synced-count'));
    final failed = find.byKey(const ValueKey('settings-failed-count'));
    expect(synced, findsOneWidget);
    expect(failed, findsOneWidget);
    expect(tester.getTopLeft(synced).dy, tester.getTopLeft(failed).dy);
    expect(find.text('查看失败日期'), findsOneWidget);
    expect(find.textContaining('2026-11-04 09:30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('主题页显示四格预览且选择后返回设置首页', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    core.Theme? chosen;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: SettingsPage(
            theme: core.Theme.PAPER_CALENDAR,
            onTheme: (theme) => chosen = theme,
            syncedDays: 2,
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-theme')),
      120,
    );
    await tester.tap(find.byKey(const ValueKey('settings-theme')));
    await tester.pumpAndSettle();
    final preview = find.descendant(
      of: find.byKey(const ValueKey('theme-STAR_MAP')),
      matching: find.byKey(const ValueKey('theme-preview-day')),
    );
    expect(preview, findsNWidgets(4));
    await tester.tap(find.byKey(const ValueKey('theme-STAR_MAP')));
    await tester.pumpAndSettle();
    expect(chosen, core.Theme.STAR_MAP);
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
