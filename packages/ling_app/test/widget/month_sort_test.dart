// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // SYS-B-017 [P1] 月视图正序倒序切换
  // 需求 REQ-16-69 / 章节 4.14
  // 屏幕 B6
  // given: 月视图有多个日期的卡片
  // when: 在顶部月份切换器旁切换正序与倒序
  // then: 正序按日期升序排列，月初在上；倒序按日期降序排列，月末在上
  // then: 默认倒序
  // then: 切换只改变卡片排列顺序，不改变卡片状态、纪念日标签与周定位高亮
  // then: 排序偏好跨会话保留且不回写后端
  testWidgets('月视图正序倒序切换', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        home: TimeWall(
          theme: core.Theme.PAPER_CALENDAR,
          initialRoute: const TimeWallRoute.month(2026, 3),
          days: const [
            DayRecord(date: '2026-03-01', synced: true, messageCount: 1),
            DayRecord(date: '2026-03-02', synced: true, messageCount: 1),
          ],
          anniversaries: const [
            core.Anniversary(id: 'a', name: '纪念', targetDate: '2026-03-01'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('day-2026-03-02'))).dx,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('day-2026-03-01'))).dx,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-01')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-01-summary')),
      findsOneWidget,
    );
    await tester.tap(find.text('正序'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('day-2026-03-01'))).dx,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('day-2026-03-02'))).dx,
      ),
    );
    expect(
      find.byKey(const ValueKey('day-card-2026-03-01-summary')),
      findsOneWidget,
    );
    expect(find.text('纪念'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool('timewall.descending'),
      false,
    );
  });
}
