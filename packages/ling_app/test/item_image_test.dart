import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/prefs/preference_store.dart';

import 'offline_client_test.dart' show MemoryStorage, accepted;

void main() {
  test('TA 视角图片引用使用独立条目标识', () async {
    final paths = <String>[];
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: MemoryStorage(),
      autoRetry: false,
      httpClient: MockClient((request) async {
        if (request.url.path == '/v1/gate/session') {
          return http.Response(
            '{"perspective":"ta","sessionToken":"ta-session"}',
            200,
          );
        }
        paths.add(request.url.path);
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);
    await client.openGateSession('960928');
    await client.queueImageRemoval('GIFT_ITEM', 'same', 'image');
    await client.flushPending();
    expect(paths, contains('/v1/images/image/refs/ta%3Asame'));
  });
  test('移除图片会删除引用，失败时保留待处理操作', () async {
    var online = false;
    var deletes = 0;
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: MemoryStorage(),
      autoRetry: false,
      httpClient: MockClient((r) async {
        expect(r.method, 'DELETE');
        deletes++;
        if (!online) throw http.ClientException('offline');
        return http.Response('{}', 200);
      }),
    );
    await client.queueImageRemoval('GIFT_ITEM', 'item', 'old-image');
    await client.flushPending();
    expect(client.pendingCount, 1);
    online = true;
    await client.flushPending();
    expect(client.pendingCount, 0);
    expect(deletes, 2);
    client.close();
  });

  test('删除条目取消尚未上传的图片', () async {
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: MemoryStorage(),
      autoRetry: false,
      httpClient: MockClient((r) async {
        expect(r.url.path, '/v1/userdata');
        return accepted(r);
      }),
    );
    await client.queueUserData([
      {
        'entity': 'PREFERENCE_ITEM',
        'entityKey': 'item',
        'payload': {'name': 'test'},
        'updatedAt': 1,
      },
    ]);
    await client.queueImage(
      'PREFERENCE_ITEM',
      'item',
      Uint8List.fromList([1, 2, 3]),
    );
    await client.queueUserData([
      {
        'entity': 'PREFERENCE_ITEM',
        'entityKey': 'item',
        'payload': {'name': 'test', 'deleted': true},
        'updatedAt': 2,
      },
    ]);
    await client.flushPending();
    expect(client.pendingCount, 0);
    client.close();
  });

  test('图片上传失败仍保存名称，重启重试后回写 imageId', () async {
    final storage = MemoryStorage();
    var imagesOnline = false;
    var imageRequests = 0;
    final writes = <Map>[];
    LingClient make() => LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: storage,
      autoRetry: false,
      httpClient: MockClient((r) async {
        if (r.url.path == '/v1/images') {
          imageRequests++;
          expect(r.headers['authorization'], 'Bearer t');
          expect(r.bodyBytes, isNotEmpty);
          if (!imagesOnline) throw http.ClientException('offline');
          return http.Response('{"imageId":"image-ok"}', 200);
        }
        if (r.method == 'POST') {
          writes.addAll((jsonDecode(r.body) as List).cast<Map>());
          return accepted(r);
        }
        throw http.ClientException('offline');
      }),
    );
    final first = make();
    final store = PreferenceStore(first);
    final item = PreferenceItem(id: 'fixture', name: '图片测试', updatedAt: 1)
      ..pendingImage = Uint8List.fromList([255, 216, 255, 217]);
    store.preferences.add(item);
    await store.savePreference(item);
    expect(writes.single['payload']['name'], '图片测试');
    expect(first.pendingCount, 1);
    store.dispose();
    first.close();
    final restarted = make();
    final restored = PreferenceStore(restarted);
    await restored.load();
    expect(restored.preferences.single.imagePending, isTrue);
    imagesOnline = true;
    await restarted.flushPending();
    expect(restarted.pendingCount, 0);
    expect(
      (await restarted.localUserData()).records.single.payload['imageId'],
      'image-ok',
    );
    expect(imageRequests, 2);
    expect(writes.last['payload']['imageId'], 'image-ok');
    restored.dispose();
    restarted.close();
  });
}
