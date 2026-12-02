import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/prefs/preference_page.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('原生喜好列表展示设计稿条目和列表头', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.add(PreferenceItem(id: 'a', name: '草莓蛋糕', updatedAt: 1));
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
    expect(find.byKey(const ValueKey('preference-list-head')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('preference-item-card-a')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('pref-filter')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pref-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pref-editor-page')), findsOneWidget);
    expect(find.byType(LingWallpaper), findsOneWidget);
    expect(find.byKey(const ValueKey('pref-type-dislike')), findsOneWidget);
    expect(find.byKey(const ValueKey('pref-star-5')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('pref-category'))).dy,
      closeTo(
        tester.getTopLeft(find.byKey(const ValueKey('pref-stars'))).dy,
        18,
      ),
    );
  });

  testWidgets('原生筛选直接展示设计稿全部分类及更多条件', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.add(PreferenceItem(id: 'a', name: '草莓蛋糕', updatedAt: 1));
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
    await tester.tap(find.byKey(const ValueKey('pref-filter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-sheet')), findsOneWidget);
    expect(find.text('类型'), findsOneWidget);
    expect(find.text('分类'), findsOneWidget);
    expect(find.text('星级'), findsOneWidget);
    expect(find.text('游戏'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('filter-categories-expand')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('filter-results')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('filter-more')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const ValueKey('filter-more')), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('native-filter-panel')),
        matching: find.byKey(const ValueKey('native-panel-slide')),
      ),
      findsWidgets,
    );
  });

  testWidgets('磨砂主题筛选面板遮住底层内容', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    addTearDown(() {
      store.dispose();
      client.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: Scaffold(body: PreferencePage(store: store)),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('pref-filter')));
    await tester.pumpAndSettle();
    final panel = tester.widget<Material>(
      find.byKey(const ValueKey('native-filter-panel')),
    );
    expect(panel.color?.a, 1);
  });

  testWidgets('礼物列表点开详情再编辑，操作面板含编辑入口', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.gifts.add(GiftItem(id: 'g', name: '蓝牙耳机', updatedAt: 1));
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
    await tester.tap(find.byKey(const ValueKey('gift-g')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gift-detail-page')), findsOneWidget);
    expect(find.text('来源喜好'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gift-detail-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gift-editor-page')), findsOneWidget);
  });

  testWidgets('礼物详情中的状态按钮立即在当前路由显示弹窗', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.gifts.add(GiftItem(id: 'g', name: '蓝牙耳机', updatedAt: 1));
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
    await tester.tap(find.byKey(const ValueKey('gift-g')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('状态').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gift-detail-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('gift-status-sheet')), findsOneWidget);
  });

  testWidgets('礼物操作面板显示对象名称和编辑动作', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.gifts.add(GiftItem(id: 'g', name: '蓝牙耳机', updatedAt: 1));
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
    await tester.longPress(find.byKey(const ValueKey('gift-g')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gift-actions')), findsOneWidget);
    expect(find.byKey(const ValueKey('gift-action-edit')), findsOneWidget);
    expect(find.text('蓝牙耳机'), findsWidgets);
  });

  testWidgets('原生礼物状态面板高亮当前状态', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.gifts.add(
      GiftItem(
        id: 'g',
        name: '蓝牙耳机',
        status: core.GiftStatus.BOUGHT,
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
    await tester.tap(find.byKey(const ValueKey('pref-tab-礼物')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('gift-g')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('gift-action-status')));
    await tester.pumpAndSettle();
    final current = tester.widget<Material>(
      find.byKey(const ValueKey('gift-status-BOUGHT')),
    );
    expect(current.color, isNotNull);
    expect(find.text('已送出与已收到'), findsOneWidget);
  });

  testWidgets('原生操作面板不遮挡主导航', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.add(PreferenceItem(id: 'p', name: '草莓', updatedAt: 1));
    addTearDown(() {
      store.dispose();
      client.close();
    });
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: PreferencePage(store: store),
          bottomNavigationBar: TextButton(
            key: const ValueKey('nav-probe'),
            onPressed: () => tapped = true,
            child: const Text('主导航'),
          ),
        ),
      ),
    );
    await tester.longPress(find.byKey(const ValueKey('pref-p')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('nav-probe')),
      warnIfMissed: false,
    );
    expect(tapped, isTrue);
  });

  testWidgets('原生搜索过滤名称，取消选图不改变记录', (tester) async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async => http.Response('{}', 200)),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.addAll([
      PreferenceItem(id: 'a', name: '草莓蛋糕', updatedAt: 1),
      PreferenceItem(id: 'b', name: '蓝色围巾', updatedAt: 2),
    ]);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.lingling/device'),
      (call) async => null,
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('app.lingling/device'),
        null,
      );
      store.dispose();
      client.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(body: PreferencePage(store: store)),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('preference-search')),
      '围巾',
    );
    await tester.pumpAndSettle();
    expect(find.text('草莓蛋糕'), findsNothing);
    await tester.tap(find.text('蓝色围巾'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('item-image-pick')));
    await tester.tap(find.byKey(const ValueKey('item-image-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(store.preferences.last.hasImage, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('礼物表单可设置来源和日期，保存完整字段', (tester) async {
    Map? saved;
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async {
        saved = (jsonDecode(r.body) as List).last as Map;
        return http.Response('{}', 200);
      }),
    );
    final store = PreferenceStore(client)..markLoaded();
    store.preferences.add(
      PreferenceItem(id: 'source', name: '来源喜好', updatedAt: 1),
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
    await tester.tap(find.byKey(const ValueKey('pref-tab-礼物')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pref-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('name-field')), '测试礼物');
    await tester.ensureVisible(find.byKey(const ValueKey('gift-source')));
    final sourceTrigger = find.descendant(
      of: find.byKey(const ValueKey('gift-source')),
      matching: find.byKey(const ValueKey('ling-select-trigger')),
    );
    await tester.tap(sourceTrigger);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ling-select-menu')), findsOneWidget);
    await tester.tap(find.text('来源喜好').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gift-unlink')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gift-unlink')));
    await tester.pumpAndSettle();
    expect(find.text('无来源'), findsOneWidget);
    await tester.tap(sourceTrigger);
    await tester.pumpAndSettle();
    await tester.tap(find.text('来源喜好').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('gift-plan-date')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('name-save')));
    await tester.pumpAndSettle();
    expect(saved?['payload']['preferenceId'], 'source');
    expect(saved?['payload']['name'], '测试礼物');
    expect(tester.takeException(), isNull);
  });
}
