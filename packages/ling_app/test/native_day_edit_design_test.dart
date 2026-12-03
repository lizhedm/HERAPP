import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/edit/day_edit.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

Future<void> _open(
  WidgetTester tester, {
  String? restoreText = 'AI 原始记录',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lingThemeData(core.Theme.PAPER_CALENDAR),
      home: const Scaffold(body: Text('入口')),
    ),
  );
  final context = tester.element(find.text('入口'));
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TextEditPage(
        title: restoreText == null ? '小本本' : '编辑总结',
        subtitle: '2026-11-21',
        initial: '原内容',
        limit: restoreText == null ? 200 : 120,
        limitHint: '总结不超过 120 字',
        abandonPrompt: '总结尚未保存，确认放弃修改？',
        restoreText: restoreText,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('总结原生编辑页展示 AI 对照与底部操作', (tester) async {
    await _open(tester);
    expect(find.text('一句话总结'), findsOneWidget);
    expect(find.text('AI 原始总结'), findsOneWidget);
    expect(find.text('AI 原始记录'), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-footer')), findsOneWidget);
    expect(find.text('3 / 120'), findsOneWidget);
  });

  testWidgets('超限禁用保存，未保存返回需要确认', (tester) async {
    await _open(tester);
    await tester.enterText(find.byKey(const ValueKey('edit-field')), '字' * 121);
    await tester.pump();
    expect(find.text('总结不超过 120 字'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('edit-save')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('edit-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('abandon-dialog')), findsOneWidget);
  });
}
