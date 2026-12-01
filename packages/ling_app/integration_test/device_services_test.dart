import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/gate/device_credentials.dart';
import 'package:ling_app/storage/local_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const storage = DeviceStorage();
  final session = DateTime.now().microsecondsSinceEpoch.toString();
  testWidgets('Android Keystore 文档可持久化中文且重建实例后可读', (tester) async {
    final key = 'device-test-$session';
    await storage.write(key, '{"note":"测试缓存与离线编辑"}');
    expect(await const DeviceStorage().read(key), '{"note":"测试缓存与离线编辑"}');
    await storage.write(key, '{}');
    expect(await storage.read(key), '{}');
    await expectLater(
      storage.write('../escape', 'x'),
      throwsA(isA<PlatformException>()),
    );
  });

  testWidgets('原生 Argon2id 验证双凭据并保留锁定', (tester) async {
    final client = LingClient(
      baseUrl: 'http://credential-test-$session',
      token: 'fixture',
      storage: storage,
      autoRetry: false,
      httpClient: MockClient(
        (r) async =>
            http.Response('{"passwordHash":"","algo":"argon2id"}', 200),
      ),
    );
    final credentials = DeviceCredentials(client);
    await credentials.initialize();
    expect(await credentials.gate.verify('QWEasdZXC@2026'), isTrue);
    expect(await credentials.content.verify('QWEasdZXC@2026'), isTrue);
    expect(credentials.content.withinGrace, isFalse);
    for (var i = 0; i < 5; i++) {
      expect(await credentials.gate.verify('wrong'), isFalse);
    }
    final restored = DeviceCredentials(client);
    await restored.initialize();
    expect(await restored.gate.verify('QWEasdZXC@2026'), isFalse);
    expect(await restored.content.verify('QWEasdZXC@2026'), isTrue);
    client.close();
  });

  testWidgets('原生选图处理缩放到 1600 像素并输出 JPEG', (tester) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, 2400, 1200),
      ui.Paint()..color = const ui.Color(0xFFB6372C),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(2400, 1200);
    final input = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    final result = (await DeviceStorage.channel
        .invokeMapMethod<String, dynamic>('prepareImage', {'bytes': input}))!;
    expect(result['width'], 1600);
    expect(result['height'], 800);
    final output = result['bytes'] as Uint8List;
    expect(output.take(2).toList(), [255, 216]);
    expect(output.length, lessThanOrEqualTo(2 * 1024 * 1024));
    image.dispose();
    picture.dispose();
    await expectLater(
      DeviceStorage.channel.invokeMethod('prepareImage', {
        'bytes': Uint8List.fromList([1, 2, 3]),
      }),
      throwsA(isA<PlatformException>()),
    );
  });

  testWidgets('加密队列在客户端重建后恢复并完成真实协议回写', (tester) async {
    var online = false;
    LingClient make() => LingClient(
      baseUrl: 'http://queue-test-$session',
      token: 'fixture',
      storage: storage,
      autoRetry: false,
      httpClient: MockClient((r) async {
        if (!online) throw http.ClientException('offline');
        final changes = jsonDecode(r.body) as List;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'results': [
                for (final c in changes)
                  {
                    'entity': c['entity'],
                    'entityKey': c['entityKey'],
                    'verdict': 'ACCEPTED',
                    'record': c,
                  },
              ],
            }),
          ),
          200,
        );
      }),
    );
    final first = make();
    await first.writeUserData([
      {
        'entity': 'GIFT_ITEM',
        'entityKey': 'synthetic',
        'updatedAt': 1,
        'payload': {'name': '集成测试礼物'},
      },
    ]);
    expect(first.pendingCount, 1);
    first.close();
    final restored = make();
    expect(
      (await restored.localUserData()).records.single.payload['name'],
      '集成测试礼物',
    );
    online = true;
    await restored.flushPending();
    expect(restored.pendingCount, 0);
    restored.close();
  });
}
