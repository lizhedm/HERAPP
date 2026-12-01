import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/anniversary_editor.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('纪念日管理呈现设计稿的搜索、列表操作和新增入口', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: AnniversaryManagePage(
          today: DateTime(2026, 12, 1),
          anniversaries: const [
            core.Anniversary(id: 'a', name: '相识', targetDate: '2026-12-15'),
          ],
        ),
      ),
    );
    expect(find.byType(LingWallpaper), findsOneWidget);
    expect(
      find.byKey(const ValueKey('anniversary-manage-search')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('anniversary-manage-row-a')),
      findsOneWidget,
    );
    expect(find.byTooltip('编辑纪念日'), findsOneWidget);
    expect(find.byTooltip('删除'), findsOneWidget);
    expect(find.text('新增纪念日'), findsOneWidget);
  });

  testWidgets('纪念日表单呈现设计稿的重复设置与实时预览', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: AnniversaryEditor(today: DateTime(2026, 12, 1)),
      ),
    );
    expect(find.byType(LingWallpaper), findsOneWidget);
    expect(
      find.byKey(const ValueKey('anniversary-repeat-options')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('anniversary-live-preview')),
      findsOneWidget,
    );
    expect(find.text('固定天数纪念日'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
  });
}
