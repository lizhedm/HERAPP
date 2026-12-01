import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ling_app/storage/local_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('更新原生通道拒绝非 HTTPS 和缺失安装包', (tester) async {
    const channel = DeviceStorage.channel;
    final invalid = {'version': '0.1.9+11', 'url': 'http://example.test/app.apk'};
    final missing = {'version': '0.1.9+11', 'url': 'https://example.test/missing.apk'};

    await expectLater(
      channel.invokeMethod<bool>('cachedUpdate', invalid),
      throwsA(isA<PlatformException>().having((error) => error.code, 'code', 'INVALID_RELEASE')),
    );
    expect(await channel.invokeMethod<bool>('cachedUpdate', missing), isFalse);
    await expectLater(
      channel.invokeMethod<void>('installUpdate', missing),
      throwsA(isA<PlatformException>().having((error) => error.code, 'code', 'INVALID_APK')),
    );
  });
}
