import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_core/ling_core.dart' as core;

void main() {
  test('删除自定义分类将引用喜好重置为其他并回写分类墓碑', () async {
    final changes = <Map>[];
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((r) async {
        changes.addAll((jsonDecode(r.body) as List).cast<Map>());
        return http.Response('{}', 200);
      }),
    );
    final store = PreferenceStore(client);
    final category = CustomPreferenceCategory(
      id: 'custom',
      name: '周末计划',
      updatedAt: 1,
    );
    await store.saveCategory(category);
    store.preferences.add(
      PreferenceItem(
        id: 'item',
        name: '远足',
        customCategoryId: 'custom',
        updatedAt: 1,
      ),
    );
    expect(store.categoryLabel(store.preferences.single), '周末计划');
    await store.deleteCategory(category);
    expect(store.preferences.single.customCategoryId, isNull);
    expect(store.preferences.single.category, core.PreferenceCategory.OTHER);
    expect(changes.last['payload']['deleted'], isTrue);
    expect(
      changes.any(
        (c) =>
            c['entity'] == 'PREFERENCE_ITEM' &&
            c['payload']['customCategoryId'] == null,
      ),
      isTrue,
    );
    expect(core.PreferenceCategory.values.length, 26);
    store.dispose();
    client.close();
  });
}
