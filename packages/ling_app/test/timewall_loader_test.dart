import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/timewall/time_wall_loader.dart';
import 'package:ling_app/timewall/time_wall_screen.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('清单、评估和封面清单同时发起请求', () async {
    final manifest = Completer<http.Response>();
    final requested = <String>[];
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'token',
      httpClient: MockClient((request) {
        requested.add(request.url.path);
        if (request.url.path == '/v1/manifest') return manifest.future;
        return _respond(request);
      }),
    );
    addTearDown(client.close);
    final loading = TimeWallLoader(client).load();
    await Future<void>.delayed(Duration.zero);
    expect(
      requested,
      containsAll(['/v1/manifest', '/v1/evaluations', '/v1/covers']),
    );
    manifest.complete(
      await _respond(
        http.Request('GET', Uri.parse('http://backend.test/v1/manifest'))
          ..headers['authorization'] = 'Bearer token',
      ),
    );
    expect(await loading, hasLength(2));
  });

  testWidgets('封面仍在下载时先显示时间墙', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final cover = Completer<http.Response>();
    final coverRequested = Completer<void>();
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'token',
      httpClient: MockClient((request) {
        if (request.url.path == '/v1/covers/default') {
          coverRequested.complete();
          return cover.future;
        }
        return _respond(request);
      }),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWallScreen(
          baseUrl: 'http://backend.test',
          token: 'token',
          client: client,
          startUnlocked: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => coverRequested.future.timeout(const Duration(seconds: 2)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('bottom-nav')), findsOneWidget);
    cover.complete(http.Response.bytes([1, 2, 3], 200));
    await tester.pumpAndSettle();
  });
  testWidgets('预览后若封面鉴权失败则退出时间墙', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'token',
      httpClient: MockClient(
        (request) => request.url.path == '/v1/covers/default'
            ? Future.value(http.Response('UNAUTHORIZED', 401))
            : _respond(request),
      ),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWallScreen(
          baseUrl: 'http://backend.test',
          token: 'token',
          client: client,
          startUnlocked: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LingSyncStateView), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom-nav')), findsNothing);
  });
  test('清单、评估与封面组装成日记录', () async {
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'token',
      httpClient: MockClient(_respond),
    );
    final records = await TimeWallLoader(client).load();

    expect(records, hasLength(2));

    final first = records.first;
    expect(first.date, '2026-11-13');
    expect(first.synced, isTrue);
    expect(first.messageCount, 4);
    expect(first.status, core.EvaluationStatus.SUCCESS);
    expect(first.overallScore, 86);
    expect(first.emotionType, core.EmotionType.HAPPY);
    expect(first.aiSummary, '今天聊了旅行。');
    expect(first.coverBytes, [1, 2, 3]);

    // 没有评估记录的日期按未评估处理，零消息日不下载封面。
    final quiet = records[1];
    expect(quiet.status, isNull);
    expect(quiet.messageCount, 0);
    expect(quiet.coverBytes, isNull);
    expect(quiet.isQuiet, isTrue);
  });

  test('令牌无效时抛出 401', () async {
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'bad',
      httpClient: MockClient(
        (request) async => http.Response('UNAUTHORIZED', 401),
      ),
    );
    expect(
      client.manifest(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.unauthorized,
          'unauthorized',
          isTrue,
        ),
      ),
    );
  });

  test('封面下载失败保留日期，重试后恢复封面', () async {
    var downloads = 0;
    final client = LingClient(
      baseUrl: 'http://backend.test',
      token: 'token',
      httpClient: MockClient((request) async {
        if (request.url.path == '/v1/covers/default' && downloads++ == 0) {
          return http.Response('', 503);
        }
        return _respond(request);
      }),
    );
    final loader = TimeWallLoader(client);
    expect((await loader.load()).first.coverBytes, isNull);
    expect(loader.failedDays.keys, ['2026-11-13']);
    expect(loader.coverVersion, 'c-1');
    final retried = await loader.load(dates: {'2026-11-13'});
    expect(retried.single.coverBytes, [1, 2, 3]);
    expect(loader.failedDays, isEmpty);
  });
}

Future<http.Response> _respond(http.Request request) async {
  expect(request.headers['authorization'], 'Bearer token');
  final body = switch (request.url.path) {
    '/v1/manifest' =>
      '{"today":"2026-11-25","days":['
          '{"date":"2026-11-13","etag":"a","messageCount":4},'
          '{"date":"2026-11-14","etag":"b","messageCount":0}]}',
    '/v1/evaluations' =>
      '{"evaluations":[{"date":"2026-11-13","status":"SUCCESS",'
          '"overallScore":86,"emotionType":"HAPPY","emotionScore":80,"intimacyScore":70,'
          '"summary":"今天聊了旅行。"}]}',
    '/v1/covers' =>
      '{"coverVersion":"c-1","covers":['
          '{"date":"2026-11-13","coverId":"default","contentHash":"sha256:abc"}]}',
    '/v1/days/2026-11-13' =>
      '{"messages":['
          '{"id":"1","senderId":"me","timestamp":"2026-11-13T01:00:00Z","type":"TEXT","content":"在吗"},'
          '{"id":"2","senderId":"ta","timestamp":"2026-11-13T01:00:10Z","type":"TEXT","content":"在"},'
          '{"id":"3","senderId":"me","timestamp":"2026-11-13T01:01:00Z","type":"TEXT","content":"晚上吃什么"},'
          '{"id":"4","senderId":"ta","timestamp":"2026-11-13T01:01:20Z","type":"TEXT","content":"火锅"}]}',
    '/v1/days/2026-11-14' => '{"messages":[]}',
    '/v1/covers/default' => null,
    '/v1/userdata' => '{"records":[]}',
    _ => throw StateError(request.url.path),
  };
  if (body == null) return http.Response.bytes([1, 2, 3], 200);
  return http.Response(
    body,
    200,
    headers: {'content-type': 'application/json'},
  );
}
