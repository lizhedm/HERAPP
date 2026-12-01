import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/storage/local_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  test('语义版本相同时比较构建号，不重复提示同一构建', () {
    const release = AppRelease('0.1.1+3', 'https://example.test/app.apk');
    expect(release.newerThan('0.1.1+2'), isTrue);
    expect(release.newerThan('0.1.1+3'), isFalse);
    expect(release.newerThan('0.1.1+4'), isFalse);
    expect(release.newerThan('0.2.0+1'), isFalse);
    const next = AppRelease('0.1.12+14', 'https://example.test/app.apk');
    expect(next.newerThan('0.1.10+12'), isTrue);
    expect(next.newerThan('0.1.11+13'), isTrue);
  });

  testWidgets('关于页用安装包版本检查更新，而不是固定的版本号', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final channel = DeviceStorage.channel;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getAppVersion');
      return '0.1.1+2';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: SettingsPage(
            theme: core.Theme.PAPER_CALENDAR,
            onTheme: (_) {},
            syncedDays: 0,
            onCheckRelease: () async =>
                const AppRelease('0.1.1+2', 'https://example.test/app.apk'),
          ),
        ),
      ),
    );
    final about = find.byKey(const ValueKey('settings-关于'));
    await tester.scrollUntilVisible(about, 100);
    await tester.ensureVisible(about);
    await tester.tap(about);
    await tester.pumpAndSettle();
    expect(find.text('0.1.1+2'), findsOneWidget);
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('当前已是最新版本'), findsOneWidget);
    expect(find.text('下载新版本'), findsNothing);
  });

  test('未发布版本返回空，有更新时校验版本号及 HTTPS 下载地址', () async {
    var body = '';
    var status = 404;
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient(
        (r) async => http.Response.bytes(utf8.encode(body), status),
      ),
    );
    expect(await client.appRelease(), isNull);
    status = 200;
    body = '{"version":"0.2.0","downloadUrl":"https://example.test/app.apk","sizeBytes":60000000,"releaseNotes":"新增年月快速选择"}';
    final release = await client.appRelease();
    expect(release!.newerThan('0.1.0'), isTrue);
    expect(release.newerThan('0.3.0'), isFalse);
    expect(release.sizeBytes, 60000000);
    expect(release.releaseNotes, '新增年月快速选择');
    body = '{"version":"0.2.0","downloadUrl":"javascript:alert(1)"}';
    await expectLater(client.appRelease(), throwsFormatException);
    body = '{"version":"0.2.0","downloadUrl":"https://example.test/app.apk","sizeBytes":-1}';
    await expectLater(client.appRelease(), throwsFormatException);
    client.close();
  });
}
