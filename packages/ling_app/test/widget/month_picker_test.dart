// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/timewall/marks.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import 'year_view_test.dart';

void main() {
  // SYS-B-004 [P0] 月份选择页为 12 格宫格，无记录月份为禁用态
  testWidgets('月份宫格状态', (tester) async {
    await pumpWall(
      tester,
      sampleDays(),
      route: const TimeWallRoute.monthPicker(2026),
    );

    final grid = tester.widget<GridView>(find.byKey(const ValueKey('month-grid')));
    final delegate = grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);
    expect(find.byKey(const ValueKey('month-cell-1')), findsOneWidget);
    // 默认视口只布局可见行，滚到底确认 12 格都在。
    await tester.drag(find.byKey(const ValueKey('month-grid')), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-cell-12')), findsOneWidget);

    // 1 月有记录：天数、天气图标、平均总分。滚回顶部再查，避免格子滚出布局范围。
    await tester.drag(find.byKey(const ValueKey('month-grid')), const Offset(0, 800));
    await tester.pumpAndSettle();
    final january = find.byKey(const ValueKey('month-cell-1'));
    expect(find.byKey(const ValueKey('month-days-1')), findsOneWidget);
    expect(find.descendant(of: january, matching: find.byType(WeatherIcon)), findsOneWidget);
    expect(find.byKey(const ValueKey('month-score-1')), findsOneWidget);

    // 3 月有记录但含未评估日期，均分只取已评估日期。
    expect(find.byKey(const ValueKey('month-days-3')), findsOneWidget);

    // 2 月无记录：禁用态，点击无响应。
    final february = find.byKey(const ValueKey('month-cell-2'));
    expect(find.byKey(const ValueKey('month-days-2')), findsOneWidget);
    expect(find.descendant(of: february, matching: find.byType(WeatherIcon)), findsNothing);
    await tester.tap(february);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-picker')), findsOneWidget);

    // 已评估日期数为 0 的月份：均分「--」、待评估图标、格子仍可点击。
    await pumpWall(
      tester,
      [day('2026-06-01', core.EvaluationStatus.PENDING, aiSummary: null, emotionType: null, balance: null)],
      route: const TimeWallRoute.monthPicker(2026),
    );
    final june = find.byKey(const ValueKey('month-cell-6'));
    expect(find.descendant(of: june, matching: find.text('--')), findsOneWidget);
    expect(find.descendant(of: june, matching: find.byKey(const ValueKey('weather-PENDING'))),
        findsOneWidget);
    await tester.tap(june);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-view-2026-6')), findsOneWidget);
  });
}
