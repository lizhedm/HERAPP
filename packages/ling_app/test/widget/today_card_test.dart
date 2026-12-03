// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  // SYS-C-011 [P0] 当天卡片可用操作与置灰项
  // 需求 REQ-16-68 / 章节 4.13
  // 屏幕 C10, C5
  // given: 服务端日期所指的当天出现在月视图中
  // when: 查看当天卡片并长按打开操作面板
  // then: 当天卡片展示日期与「今天」标识
  // then: 不展示总结、天气评分、情绪、互动统计与对话流
  // then: 仅添加小本本与收藏 / 取消收藏可用，编辑总结、重新评估、互动统计、对话流置灰不可用
  // then: 长按面板只启用收藏与小本本两项
  // then: 当天有小本本时展示小本本图标，命中纪念日时展示纪念日标签
  testWidgets('当天卡片可用操作', (tester) async {
    final today = DateTime.now();
    final date = today.toIso8601String().substring(0, 10);
    await tester.pumpWidget(
      MaterialApp(
        home: TimeWall(
          theme: core.Theme.PAPER_CALENDAR,
          initialRoute: TimeWallRoute.month(today.year, today.month),
          days: [
            DayRecord(
              date: date,
              synced: true,
              messageCount: 8,
              note: '今天的小本本',
              hasNote: true,
              overallScore: 92,
            ),
          ],
          anniversaries: [
            core.Anniversary(id: 'today', name: '今天的纪念日', targetDate: date),
          ],
        ),
      ),
    );
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('今天的纪念日'), findsOneWidget);
    expect(find.byKey(const ValueKey('weather-score')), findsNothing);
    await tester.longPress(find.byKey(ValueKey('day-card-body-$date')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.byKey(const ValueKey('action-favorite')))
          .onTap,
      isNotNull,
    );
    expect(
      tester.widget<ListTile>(find.byKey(const ValueKey('action-note'))).onTap,
      isNotNull,
    );
    expect(
      tester
          .widget<ListTile>(find.byKey(const ValueKey('action-summary')))
          .onTap,
      isNull,
    );
    expect(
      tester
          .widget<ListTile>(find.byKey(const ValueKey('action-reevaluate')))
          .onTap,
      isNull,
    );
  });
}
