import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/storage/local_store.dart';

class MemoryStorage implements LocalStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

Map<String, Object?> change(String text, int stamp) => {
  'entity': 'DAY_CARD_USER_DATA',
  'entityKey': '2026-11-21',
  'payload': {'note': text},
  'updatedAt': stamp,
};
http.Response accepted(http.Request request) => http.Response(
  jsonEncode({
    'results': [
      for (final c in jsonDecode(request.body) as List)
        {
          'entity': c['entity'],
          'entityKey': c['entityKey'],
          'verdict': 'ACCEPTED',
          'record': c,
        },
    ],
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('服务端全量记录会清除视角缓存中的历史串读', () async {
    var leaked = true;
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
        return http.Response(
          jsonEncode({
            'records': leaked
                ? [
                    {
                      'entity': 'PREFERENCE_ITEM',
                      'entityKey': 'old',
                      'payload': {'name': '错误缓存'},
                      'updatedAt': 1,
                    },
                  ]
                : [],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.close);
    await client.openGateSession('960928');
    expect((await client.userData()).records, hasLength(1));
    leaked = false;
    expect((await client.userData()).records, isEmpty);
  });
  test('两种门禁视角的喜好缓存互不读取', () async {
    final storage = MemoryStorage();
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: storage,
      autoRetry: false,
      httpClient: MockClient((request) async {
        if (request.url.path == '/v1/gate/session') {
          final password = (jsonDecode(request.body) as Map)['password'];
          final side = password == '960928' ? 'ta' : 'me';
          return http.Response(
            jsonEncode({'perspective': side, 'sessionToken': '$side-token'}),
            200,
          );
        }
        if (request.method == 'GET') {
          final side = request.headers['X-Gate-Session'] == 'ta-token'
              ? 'TA'
              : '我';
          return http.Response(
            jsonEncode({
              'records': [
                {
                  'entity': 'PREFERENCE_ITEM',
                  'entityKey': 'same',
                  'payload': {'name': '$side的喜好'},
                  'updatedAt': 1,
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return accepted(request);
      }),
    );
    addTearDown(client.close);
    await client.openGateSession('920921');
    expect((await client.userData()).records.single.payload['name'], '我的喜好');
    client.clearGateSession();
    await client.openGateSession('960928');
    expect((await client.userData()).records.single.payload['name'], 'TA的喜好');
    expect(
      (await client.localUserData()).records.single.payload['name'],
      'TA的喜好',
    );
  });
  test('离线编辑持久化，重启后可读，重试成功才移除队列', () async {
    final storage = MemoryStorage();
    var online = false;
    var serverRecords = <Map<String, Object?>>[];
    final transport = MockClient((r) async {
      if (!online) throw http.ClientException('offline');
      if (r.method == 'POST') {
        serverRecords = [
          for (final item in jsonDecode(r.body) as List)
            (item as Map).cast<String, Object?>(),
        ];
        return accepted(r);
      }
      return http.Response(
        jsonEncode({'records': serverRecords}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    LingClient make() => LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: transport,
      storage: storage,
      autoRetry: false,
    );
    final first = make();
    await first.writeUserData([change('离线小本本', 1)]);
    expect(first.pendingCount, 1);
    final restarted = make();
    expect((await restarted.userData()).records.single.payload['note'], '离线小本本');
    expect(restarted.pendingCount, 1);
    online = true;
    await restarted.flushPending();
    expect(restarted.pendingCount, 0);
    expect((await restarted.userData()).records.single.payload['note'], '离线小本本');
    first.close();
    restarted.close();
  });

  test('同步期间再次编辑不会被较早的响应从队列删除', () async {
    final storage = MemoryStorage();
    final reply = Completer<http.Response>();
    final sent = Completer<http.Request>();
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: storage,
      autoRetry: false,
      httpClient: MockClient((r) {
        sent.complete(r);
        return reply.future;
      }),
    );
    // First persist without sending; resume submission explicitly.
    await client.queueUserData([change('第一版', 1)]);
    final flushing = client.flushPending();
    final request = await sent.future;
    await client.queueUserData([change('第二版', 2)]);
    reply.complete(accepted(request));
    await flushing;
    expect(client.pendingCount, 1);
    expect(
      (await client.localUserData()).records.single.payload['note'],
      '第二版',
    );
    client.close();
  });

  test('STALE 使用远端记录，认证失败不会伪装成缓存成功', () async {
    var unauthorized = false;
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: MemoryStorage(),
      autoRetry: false,
      httpClient: MockClient((r) async {
        if (unauthorized) return http.Response('', 401);
        if (r.method == 'GET') return http.Response('{"records":[]}', 200);
        return http.Response(
          jsonEncode({
            'results': [
              {
                'entity': 'DAY_CARD_USER_DATA',
                'entityKey': '2026-11-21',
                'verdict': 'STALE',
                'record': change('远端更新', 9),
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    await client.writeUserData([change('旧内容', 1)]);
    expect(client.pendingCount, 0);
    expect(client.conflictCount, 1);
    expect(
      (await client.localUserData()).records.single.payload['note'],
      '远端更新',
    );
    await client.userData();
    unauthorized = true;
    await expectLater(
      client.userData(),
      throwsA(
        isA<ApiException>().having((e) => e.unauthorized, 'unauthorized', true),
      ),
    );
    client.close();
  });

  test('已读取的日文件在离线重启后可用，未缓存日期仍报错', () async {
    final storage = MemoryStorage();
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: storage,
      httpClient: MockClient(
        (r) async => http.Response('{"messages":[]}', 200),
      ),
      autoRetry: false,
    );
    await client.dayFile('2026-11-21');
    client.close();
    final offline = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: storage,
      httpClient: MockClient(
        (r) async => throw http.ClientException('offline'),
      ),
      autoRetry: false,
    );
    expect((await offline.dayFile('2026-11-21')).messages, isEmpty);
    await expectLater(
      offline.dayFile('2026-11-22'),
      throwsA(isA<http.ClientException>()),
    );
    offline.close();
  });
}
