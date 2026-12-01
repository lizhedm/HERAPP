// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/anniversary_editor.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  // SYS-G-008 [P1] 新增纪念日与重复设置
  // 需求 REQ-16-66 / 章节 8.7
  // 屏幕 G8, G6
  // given: 在回忆时间线中新增纪念日
  // when: 填写事件名称、目标日并选择重复设置后保存
  // then: 事件名称必填且不超过 20 字
  // then: 目标日在未来显示倒数，在过去显示为正数
  // then: 重复设置支持不重复与每 x 周 / 月 / 年重复
  // then: 保存后纪念日按日期倒序出现在时间线
  testWidgets('新增纪念日倒数与重复', (tester) async {
    core.Anniversary? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: AnniversaryEditor(
          today: DateTime(2026, 12, 1),
          onSave: (item) async {
            saved = item;
            return item;
          },
        ),
      ),
    );
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(find.text('请填写 1-20 字名称、目标日和有效的重复间隔'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '相识纪念日');
    await tester.tap(find.text('选择日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('距离还有 11 天'), findsOneWidget);
    await tester.tap(find.text('每周'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '2');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(saved?.name, '相识纪念日');
    expect(saved?.targetDate, '2026-12-12');
    expect(saved?.repeatUnit, core.AnniversaryRepeatUnit.WEEK);
    expect(saved?.repeatInterval, 2);
  });
}
