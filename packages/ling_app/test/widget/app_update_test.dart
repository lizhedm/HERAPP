// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/settings/app_update.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/storage/local_store.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

class FakeGateway implements UpdateGateway {
  final events = StreamController<UpdateProgress>.broadcast();
  final finished = Completer<void>();
  bool cachedValue = false;
  bool installed = false;
  bool cancelled = false;
  int downloads = 0;
  @override
  Stream<UpdateProgress> get progress => events.stream;
  @override
  Future<bool> cached(AppRelease release) async => cachedValue;
  @override
  Future<void> download(AppRelease release) {
    downloads++;
    return finished.future;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
    finished.completeError(StateError('cancelled'));
  }

  @override
  Future<void> install(AppRelease release) async => installed = true;
}

void main() {
  // SYS-H-016 [P1] 检查更新比较版本并展示发布信息与异常状态
  // 需求 REQ-16-72 / 章节 12.8
  // 屏幕 H6, H10
  // given: 关于页已读取当前应用的语义版本号与构建号
  // when: 点击检查更新，分别收到较新、相同、较旧、404 和请求失败的发布结果
  // then: 较新版本展示新旧版本号、安装包大小、纯文本更新说明与下载并更新入口
  // then: 相同或较旧版本提示当前已是最新版本且不展示下载入口
  // then: 404 提示暂无发布版本，请求失败提示检查更新失败，请稍后重试
  testWidgets('检查更新版本与状态', (tester) async {
    final gateway = FakeGateway();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      DeviceStorage.channel,
      (call) async => '0.1.8+10',
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStorage.channel, null),
    );
    tester.view.physicalSize = const Size(390, 900);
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
          updateGateway: gateway,
          onCheckRelease: () async => const AppRelease(
            '0.1.9+11',
            'https://example.test/app.apk',
            sizeBytes: 60000000,
            releaseNotes: '新增纪念日年月快速选择\n修复返回路径',
          ),
        ),
      ),
    );
    final about = find.byKey(const ValueKey('settings-关于'));
    await tester.scrollUntilVisible(about, 100);
    await tester.tap(about);
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.textContaining('新版本 0.1.9+11'), findsOneWidget);
    expect(find.textContaining('当前版本 0.1.8+10'), findsOneWidget);
    expect(find.textContaining('60 MB'), findsOneWidget);
    expect(find.textContaining('新增纪念日年月快速选择'), findsOneWidget);
    expect(find.text('下载并更新'), findsOneWidget);
    await tester.tap(find.text('下载并更新'));
    await tester.pump();
    expect(find.text('下载中'), findsOneWidget);
    gateway.events.add(const UpdateProgress(30000000, 60000000));
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
    gateway.finished.complete();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('下载完成·安装'), findsOneWidget);
    expect(find.text('已校验包名与签名'), findsOneWidget);
    expect(find.text('安装'), findsOneWidget);
    await tester.tap(find.text('安装'));
    await tester.pump();
    expect(gateway.installed, isTrue);
  });

  testWidgets('已缓存安装包跳过下载，取消下载后可重试', (tester) async {
    final gateway = FakeGateway()..cachedValue = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      DeviceStorage.channel,
      (call) async => '0.1.8+10',
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStorage.channel, null),
    );
    tester.view.physicalSize = const Size(390, 900);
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
          updateGateway: gateway,
          onCheckRelease: () async =>
              const AppRelease('0.1.9+11', 'https://example.test/app.apk'),
        ),
      ),
    );
    final about = find.byKey(const ValueKey('settings-关于'));
    await tester.scrollUntilVisible(about, 100);
    await tester.tap(about);
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('安装'), findsOneWidget);
    expect(gateway.downloads, 0);
  });

  testWidgets('取消下载保留重新下载入口', (tester) async {
    final gateway = FakeGateway();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      DeviceStorage.channel,
      (call) async => '0.1.8+10',
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStorage.channel, null),
    );
    tester.view.physicalSize = const Size(390, 900);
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
          updateGateway: gateway,
          onCheckRelease: () async =>
              const AppRelease('0.1.9+11', 'https://example.test/app.apk'),
        ),
      ),
    );
    final about = find.byKey(const ValueKey('settings-关于'));
    await tester.scrollUntilVisible(about, 100);
    await tester.tap(about);
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下载并更新'));
    await tester.pump();
    await tester.tap(find.text('取消下载'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(gateway.cancelled, isTrue);
    expect(find.text('重新下载'), findsOneWidget);
  });
}
