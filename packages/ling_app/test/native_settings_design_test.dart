import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/settings/app_update.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/storage/local_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('设置的主题、显示、规则和关于页使用原生设计结构', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: SettingsPage(
          theme: core.Theme.PAPER_CALENDAR,
          onTheme: (_) {},
          syncedDays: 0,
          onCheckRelease: () async => null,
        ),
      ),
    );
    expect(find.byType(LingWallpaper), findsOneWidget);

    await _open(tester, 'settings-theme');
    expect(find.byType(LingThemeTile), findsNWidgets(4));
    expect(find.byKey(const ValueKey('settings-theme-grid')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-theme-scope')), findsOneWidget);
    await _back(tester);

    await _open(tester, 'settings-显示偏好');
    expect(
      find.byKey(const ValueKey('settings-display-controls')),
      findsOneWidget,
    );
    expect(find.text('曲线叠加显示'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is LingSegmented),
      findsNWidgets(2),
    );
    expect(find.textContaining('进入月视图时的初始化'), findsOneWidget);
    await _back(tester);

    await _open(tester, 'settings-封面与天气规则');
    expect(
      find.byKey(const ValueKey('settings-rules-weather')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-rules-cover-card')),
      findsOneWidget,
    );
    await _back(tester);

    await _open(tester, 'settings-关于');
    expect(find.byKey(const ValueKey('settings-about-brand')), findsOneWidget);
    expect(find.text('LL'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-about-update')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('检查更新页分区显示版本、纯文本说明和下载命令', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      DeviceStorage.channel,
      (call) async => '0.1.14+16',
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStorage.channel, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: SettingsPage(
          theme: core.Theme.PAPER_CALENDAR,
          onTheme: (_) {},
          syncedDays: 0,
          updateGateway: const _Gateway(),
          onCheckRelease: () async => const AppRelease(
            '0.1.15+17',
            'https://example.test/app.apk',
            sizeBytes: 60000000,
            releaseNotes: '修复主题布局\n调整天气说明',
          ),
        ),
      ),
    );
    await _open(tester, 'settings-关于');
    await tester.tap(find.byKey(const ValueKey('settings-about-update')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-update-info')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-update-notes')), findsOneWidget);
    expect(find.text('下载并更新'), findsOneWidget);
    expect(find.text('修复主题布局\n调整天气说明'), findsOneWidget);
  });
}

Future<void> _open(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.scrollUntilVisible(target, 150);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Back'));
  await tester.pumpAndSettle();
}

class _Gateway implements UpdateGateway {
  const _Gateway();
  @override
  Stream<UpdateProgress> get progress => const Stream.empty();
  @override
  Future<bool> cached(AppRelease release) async => false;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> download(AppRelease release) async {}
  @override
  Future<void> install(AppRelease release) async {}
}
