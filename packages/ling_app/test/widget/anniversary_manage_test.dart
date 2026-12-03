// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/anniversary_editor.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  // SYS-G-010 [P1] 纪念日管理增删改查并联动时间线
  // 需求 REQ-16-71 / 章节 8.8
  // 屏幕 G10, G6
  // given: 已存在多个纪念日，时间线此前已展示这些纪念日条目
  // when: 进入纪念日管理页，对纪念日新增、编辑、删除，并按名称搜索
  // then: 纪念日管理页按目标日倒序展示全部纪念日，支持按名称搜索，清空搜索恢复全部
  // then: 新增或编辑纪念日后，时间线对应条目与时间墙 / 月视图纪念日标签随之更新
  // then: 删除纪念日后，其时间线条目与时间墙标签立即移除，小本本与其他纪念日不受影响
  testWidgets('纪念日管理增删改查并联动时间线', (tester) async {
    final deleted = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AnniversaryManagePage(
          today: DateTime(2026, 12, 1),
          anniversaries: const [
            core.Anniversary(id: 'a', name: '相识', targetDate: '2026-12-15'),
            core.Anniversary(id: 'b', name: '旅行', targetDate: '2026-12-20'),
          ],
          onSave: (item) async => item.id.isEmpty
              ? core.Anniversary(
                  id: 'new',
                  name: item.name,
                  targetDate: item.targetDate,
                )
              : item,
          onDelete: (item) async => deleted.add(item.id),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('旅行')).dy,
      lessThan(tester.getTopLeft(find.text('相识')).dy),
    );
    await tester.enterText(find.byType(TextField).first, '旅');
    await tester.pump();
    expect(find.text('相识'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();
    await tester.tap(find.text('相识'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '相知');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('相知'), findsOneWidget);
    await tester.tap(find.text('新增纪念日'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '初见');
    await tester.tap(find.text('选择日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('初见'), findsOneWidget);
    final row = find.ancestor(
      of: find.text('旅行'),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(of: row, matching: find.byTooltip('删除')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(deleted, ['b']);
    expect(find.text('旅行'), findsNothing);
    expect(find.text('相知'), findsOneWidget);
  });
}
