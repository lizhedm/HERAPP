import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'dart:convert';

import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/gate/device_credentials.dart';
import 'package:ling_app/gate/password_gate.dart';
import 'package:ling_app/storage/local_store.dart';

import 'offline_client_test.dart' show MemoryStorage;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('门禁与内容凭据同时请求', () async {
    final gateResponse = Completer<http.Response>();
    final requested = <String>[];
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: MemoryStorage(),
      autoRetry: false,
      httpClient: MockClient((request) {
        requested.add(request.url.path);
        if (request.url.path == '/v1/gate') return gateResponse.future;
        return Future.value(http.Response('{}', 200));
      }),
    );
    addTearDown(client.close);
    final credentials = DeviceCredentials(client);
    await credentials.initialize();
    final refreshing = credentials.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(
      requested,
      containsAll(['/v1/gate', '/v1/gate/ta', '/v1/content-gate']),
    );
    gateResponse.complete(http.Response('{}', 200));
    await refreshing;
  });

  test('TA 门禁密码进入独立视角', () async {
    var localChecks = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DeviceStorage.channel, (call) async {
          if (call.method != 'verifyCredential') return null;
          localChecks++;
          final args = call.arguments as Map;
          return args['password'] == '960928' &&
              (args['hash'] as String).endsWith('Q5');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DeviceStorage.channel, null),
    );
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      storage: MemoryStorage(),
      autoRetry: false,
      httpClient: MockClient((request) async {
        if (request.url.path == '/v1/gate/session') {
          if (jsonDecode(request.body)['password'] != '960928') {
            return http.Response('INVALID_GATE_PASSWORD', 401);
          }
          return http.Response(
            jsonEncode({'perspective': 'ta', 'sessionToken': 'ta-session'}),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);
    final credentials = DeviceCredentials(
      client,
      allowDevelopmentCredentials: false,
    );
    await credentials.document.update((state) {
      state['gate.hash'] = r'$argon2id$v=19$m=65536,t=3,p=1$bGluZy1nYXRlLTAwMDAwMQ$nK548SHSDFdeCQKxTI6HMmoBEz3TkFS6MKjyHAh6QQ4';
      state['gate_ta.hash'] = r'$argon2id$v=19$m=65536,t=3,p=1$bGluZy1nYXRlLTAwMDAwMQ$nK548SHSDFdeCQKxTI6HMmoBEz3TkFS6MKjyHAh6QQ5';
    });
    await credentials.initialize();
    expect(await credentials.gate.verify('wrong'), isFalse);
    expect(await credentials.gate.verify('960928'), isTrue);
    expect(client.perspective, 'ta');
    expect(localChecks, 0);
  });
  test('发布门禁没有后端凭据时不使用默认密码，也不消耗失败次数', () async {
    final client = LingClient(
      baseUrl: 'https://example.test',
      token: 'fixture',
      storage: MemoryStorage(),
      autoRetry: false,
    );
    addTearDown(client.close);
    final credentials = DeviceCredentials(
      client,
      allowDevelopmentCredentials: false,
    );
    await credentials.initialize();

    expect(credentials.hasGateCredential, isFalse);
    for (final gate in [credentials.gate, credentials.content]) {
      await expectLater(
        gate.verify(PasswordGate.defaultPassword),
        throwsStateError,
      );
      expect(gate.failures, 0);
      expect(gate.withinGrace, isFalse);
    }
  });

  test('异步凭据校验不接受旧默认密码，锁定跨重启保留', () async {
    Map<String, Object?> saved = {};
    PasswordGate make() => PasswordGate(
      verifier: (password) async => password == 'new-password',
      onStateChanged: (value) async {
        saved = value;
      },
    );
    final now = DateTime(2026, 11, 27);
    final gate = make();
    for (var i = 0; i < 5; i++) {
      expect(
        await gate.verify(PasswordGate.defaultPassword, now: now),
        isFalse,
      );
    }
    final restarted = make()..restore(saved);
    expect(
      await restarted.verify(
        'new-password',
        now: now.add(const Duration(seconds: 30)),
      ),
      isFalse,
    );
    expect(
      await restarted.verify(
        'wrong',
        now: now.add(const Duration(seconds: 61)),
      ),
      isFalse,
    );
    expect(restarted.lockedUntil, now.add(const Duration(seconds: 121)));
    expect(
      await restarted.verify(
        'new-password',
        now: now.add(const Duration(seconds: 122)),
      ),
      isTrue,
    );
    expect(saved['failures'], 0);
    expect((make()..restore(saved)).withinGrace, isFalse);
  });

  test('校验器失败不开放门禁，也不计作密码错误', () async {
    final gate = PasswordGate(
      verifier: (_) async => throw StateError('unavailable'),
    );
    await expectLater(gate.verify('anything'), throwsStateError);
    expect(gate.withinGrace, isFalse);
    expect(gate.failures, 0);
  });
}
