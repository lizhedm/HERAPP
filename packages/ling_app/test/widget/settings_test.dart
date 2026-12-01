// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_screen.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // SYS-H-001 [P0] 设置首页分组展示各入口与同步摘要
  // 需求 REQ-16-29 / 章节 12.1
  // 屏幕 H1
  // given: 已完成一次部分成功的同步，失败天数不为零
  // when: 进入设置首页
  // then: 同步分组展示同步状态、上次同步时间、已同步天数、失败天数与立即同步按钮
  // then: 失败天数不为零时提供查看失败日期入口
  // then: 偏好分组展示聊天记录可见性的当前状态与当前主题名称
  // then: 聊天记录可见性行下方说明仅本机生效且更改需要内容密码
  // then: 页面含同步、偏好、说明、其他四个分组
  testWidgets('设置首页分组', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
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
            syncedDays: 3,
          ),
        ),
      ),
    );
    for (final label in [
      '同步状态',
      '上次同步',
      '3 天',
      '失败天数',
      '立即同步',
      '偏好',
      '纸月历',
      '说明',
      '其他',
    ]) {
      final row = find.text(label);
      await tester.scrollUntilVisible(row, 100);
      expect(row, findsOneWidget);
    }
    expect(find.text('查看失败日期'), findsNothing);
  });

  testWidgets('从应用设置重试单日及全部失败日期', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final requests = <String>[];
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'fixture',
      httpClient: MockClient((request) async {
        final path = request.url.path;
        if (path.startsWith('/v1/covers/')) {
          final firstAttempt = !requests.contains(path);
          requests.add(path);
          if (firstAttempt) return http.Response('', 503);
          return http.Response.bytes([1, 2, 3], 200);
        }
        return http.Response(switch (path) {
          '/v1/manifest' =>
            '{"today":"2026-11-26","days":['
                '{"date":"2026-11-24","etag":"a","messageCount":2},'
                '{"date":"2026-11-25","etag":"b","messageCount":2}]}',
          '/v1/evaluations' => '{"evaluations":[]}',
          '/v1/covers' =>
            '{"coverVersion":"fixture","covers":['
                '{"date":"2026-11-24","coverId":"first","contentHash":"a"},'
                '{"date":"2026-11-25","coverId":"second","contentHash":"b"}]}',
          '/v1/userdata' => '{"records":[]}',
          _ => throw StateError(path),
        }, 200);
      }),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWallScreen(
          baseUrl: 'http://backend.test',
          token: 'fixture',
          client: client,
          startUnlocked: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('同步部分完成'), findsOneWidget);
    await tester.tap(find.text('查看失败日期'));
    await tester.pumpAndSettle();
    expect(find.text('封面下载失败（HTTP 503）'), findsNWidgets(2));
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ListTile, '2026-11-24'),
        matching: find.text('重试'),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, [
      '/v1/covers/first',
      '/v1/covers/second',
      '/v1/covers/first',
    ]);
    expect(find.text('2026-11-24'), findsNothing);
    expect(find.text('2026-11-25'), findsOneWidget);
    await tester.tap(find.text('重试全部失败项（1）'));
    await tester.pumpAndSettle();
    expect(find.text('没有待重试的日期'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('查看失败日期'), findsNothing);
    expect(find.text('同步完成'), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom-nav')), findsOneWidget);
  });
}
