// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  // SYS-B-016 [P1] 时间墙日卡片以彩色标签标记纪念日
  // 需求 REQ-16-67 / 章节 4.12, 8.7
  // 屏幕 B5
  // given: 月视图中有日期命中了纪念日
  // given: 已存在多个纪念日，颜色按创建顺序分配
  // when: 浏览月视图的日卡片
  // then: 当天命中的纪念日以彩色标签展示在日卡片上，标签文字为纪念日名称
  // then: 同一纪念日在所有日期上颜色一致，不同纪念日颜色不同
  // then: 每张卡片最多展示 3 个标签，超出折叠为「+N」
  // then: 标签在封面态与总结态均展示，当天卡片、无消息日与未同步日同样展示
  // then: 标签只读，点击标签不跳转
  testWidgets('时间墙纪念日彩色标签', (tester) async {
    const items = [
      core.Anniversary(
        id: 'a',
        name: '甲',
        targetDate: '2026-12-01',
        createdAt: 1,
      ),
      core.Anniversary(
        id: 'b',
        name: '乙',
        targetDate: '2026-12-01',
        createdAt: 2,
      ),
      core.Anniversary(
        id: 'c',
        name: '丙',
        targetDate: '2026-12-01',
        createdAt: 3,
      ),
      core.Anniversary(
        id: 'd',
        name: '丁',
        targetDate: '2026-12-01',
        createdAt: 4,
      ),
    ];
    Future<void> render(DayRecord record, core.CardState face) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  child: DayCard(
                    record: record,
                    face: face,
                    anniversaries: items,
                    allAnniversaries: items,
                    onToggle: () {},
                    onOpen: () {},
                  ),
                ),
              ),
            ),
          ),
        );
    const day = DayRecord(date: '2026-12-01', synced: true, messageCount: 1);
    await render(day, core.CardState.COVER);
    expect(find.text('甲'), findsOneWidget);
    expect(find.text('丙'), findsOneWidget);
    expect(find.text('丁'), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    final first = tester.widget<Text>(find.text('甲')).style!.color;
    final second = tester.widget<Text>(find.text('乙')).style!.color;
    expect(first, isNot(second));
    await render(day, core.CardState.SUMMARY);
    expect(find.text('甲'), findsOneWidget);
    await render(
      const DayRecord(date: '2026-12-01', synced: true, messageCount: 0),
      core.CardState.COVER,
    );
    expect(find.text('甲'), findsOneWidget);
    await render(
      const DayRecord(date: '2026-12-01', synced: false, messageCount: 0),
      core.CardState.COVER,
    );
    expect(find.text('甲'), findsOneWidget);
  });
}
