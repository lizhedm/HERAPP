import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/prefs/category_page.dart';
import 'package:ling_app/prefs/preference_page.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('分类管理按设计稿区分内置与自定义分类并可选回表单', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
    );
    final store = PreferenceStore(client)..markLoaded();
    store.categories.add(
      CustomPreferenceCategory(id: 'custom', name: '甜点', updatedAt: 1),
    );
    addTearDown(() {
      store.dispose();
      client.close();
    });
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => selected = await Navigator.of(context)
                    .push<String>(
                      MaterialPageRoute(
                        builder: (_) => CategoryPage(store: store),
                      ),
                    ),
                child: const Text('打开分类'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开分类'));
    await tester.pumpAndSettle();
    expect(find.text('选择分类'), findsOneWidget);
    expect(find.text('内置分类'), findsOneWidget);
    expect(find.text('我的分类'), findsOneWidget);
    expect(find.text('不可编辑'), findsOneWidget);
    expect(find.text('删除自定义分类后'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('category-custom-custom')),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('category-custom-custom')),
    );
    await tester.tap(find.byKey(const ValueKey('category-custom-custom')));
    await tester.pumpAndSettle();
    expect(selected, 'custom:custom');
  });

  testWidgets('从添加喜好进入分类管理后选择自定义分类会回填', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
    );
    final store = PreferenceStore(client)..markLoaded();
    store.categories.add(
      CustomPreferenceCategory(id: 'custom', name: '甜点', updatedAt: 1),
    );
    addTearDown(() {
      store.dispose();
      client.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(body: PreferencePage(store: store)),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('pref-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('分类管理 / 新增分类'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('category-custom-custom')),
    );
    await tester.tap(find.byKey(const ValueKey('category-custom-custom')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LingSelect<String>>(
            find.byKey(const ValueKey('pref-category')),
          )
          .value,
      'custom:custom',
    );
  });
}
