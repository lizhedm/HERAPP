import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/prefs/preference_page.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('不喜欢的操作面板不提供加入礼物清单', (tester) async {
    final client = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.add(
      PreferenceItem(
        id: 'dislike',
        name: '苦瓜',
        type: core.PreferenceType.DISLIKE,
        updatedAt: 1,
      ),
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
    final item = find.byKey(const ValueKey('preference-item-card-dislike'));
    await tester.tap(
      find.descendant(of: item, matching: find.byTooltip('喜好操作')),
    );
    await tester.pumpAndSettle();
    expect(find.text('编辑'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('加入礼物清单'), findsNothing);
  });

  testWidgets('新增礼物的关联喜好下拉仅列出喜欢', (tester) async {
    final client = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.addAll([
      PreferenceItem(id: 'like', name: '草莓', updatedAt: 1),
      PreferenceItem(
        id: 'dislike',
        name: '苦瓜',
        type: core.PreferenceType.DISLIKE,
        updatedAt: 2,
      ),
    ]);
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
    await tester.tap(find.byKey(const ValueKey('pref-tab-礼物')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pref-add')));
    await tester.pumpAndSettle();
    final select = tester.widget<LingSelect<String>>(
      find.byKey(const ValueKey('gift-source')),
    );
    expect(select.items.where((item) => item.value == 'like'), hasLength(1));
    expect(select.items.where((item) => item.value == 'dislike'), isEmpty);
  });
}
