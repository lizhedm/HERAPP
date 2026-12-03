// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/memory_page.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  // SYS-G-006 [P1] 回忆时间线倒序且只展示有数据日期
  // 需求 REQ-16-64, REQ-16-65 / 章节 8.5, 8.6
  // 屏幕 G1, G6
  // given: 存在有小本本的日期与纪念日
  // given: 纪念日只纳入今天及未来 90 天内的发生日
  // when: 进入回忆页，默认落在时间线 Tab
  // then: 回忆页顶部有「时间线」「高光」两个 Tab，默认时间线
  // then: 时间线按日期倒序排列
  // then: 只展示有小本本或纪念日的日期，其他日期不展示
  // then: 目标日在未来的纪念日置顶并显示倒数
  // then: 历史小本本仍展示，未来超过 90 天的纪念日不展示
  testWidgets('时间线倒序仅展示有数据日期', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MemoryPage(
            today: DateTime(2026, 12, 1),
            days: const [
              DayRecord(
                date: '2024-01-01',
                synced: true,
                messageCount: 1,
                note: '旧小本本',
              ),
              DayRecord(date: '2026-12-02', synced: true, messageCount: 1),
            ],
            anniversaries: const [
              core.Anniversary(
                id: 'soon',
                name: '即将到来',
                targetDate: '2026-12-05',
              ),
              core.Anniversary(id: 'far', name: '太远', targetDate: '2027-06-01'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('时间线'), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-2026-12-05')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-2024-01-01')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-2026-12-02')), findsNothing);
    expect(find.text('距离还有 4 天 · 2026-12-05'), findsOneWidget);
    expect(find.text('太远'), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('timeline-2026-12-05'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('timeline-2024-01-01'))).dy,
      ),
    );
  });

  // SYS-G-007 [P2] 时间线空状态
  // 需求 REQ-16-65 / 章节 8.6
  // 屏幕 G7
  // given: 未来 90 天没有纪念日且没有任何小本本
  // when: 进入时间线 Tab
  // then: 展示空状态文案「这段时间没有即将到来的纪念日」
  // then: 提供「去添加纪念日」入口
  testWidgets('时间线空状态', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MemoryPage(days: const [], today: DateTime(2026, 12, 1)),
        ),
      ),
    );
    expect(find.text('未来90天没有纪念日或还未添加小本本'), findsOneWidget);
    await tester.tap(find.text('去添加纪念日'));
    await tester.pumpAndSettle();
    expect(find.text('新增纪念日'), findsOneWidget);
  });
}
