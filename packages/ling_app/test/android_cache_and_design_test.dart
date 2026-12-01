import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/detail/day_detail_screen.dart';
import 'package:ling_app/memory/memory_page.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import 'offline_client_test.dart' show MemoryStorage;

const date = '2026-11-21';
const day = DayRecord(date: date, synced: true, messageCount: 1);

http.Response file(String revision, String text) => http.Response(
  jsonEncode({
    'fileHash': revision,
    'messages': [
      {
        'id': 'fixture',
        'senderId': 'me',
        'timestamp': '2026-11-21T03:15:00Z',
        'type': 'TEXT',
        'content': text,
      },
    ],
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('日详情先显示持久化缓存，后台更新后才替换内容', (tester) async {
    final storage = MemoryStorage();
    final seed = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
      storage: storage,
      httpClient: MockClient((_) async => file('a123', '旧消息')),
    );
    await seed.dayFile(date);
    seed.close();
    final response = Completer<http.Response>();
    String? validator;
    final client = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
      storage: storage,
      httpClient: MockClient((request) {
        validator = request.headers['if-none-match'];
        return response.future;
      }),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: DayDetailScreen(record: day, client: client, onBack: () {}),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('旧消息'), findsOneWidget);
    expect(validator, '"a123"');
    response.complete(file('a124', '新消息'));
    await tester.pumpAndSettle();
    expect(find.text('新消息'), findsOneWidget);
    expect(find.text('旧消息'), findsNothing);
  });

  testWidgets('回忆卡片有设计稿的窄封面、摘要及隐藏态提示', (tester) async {
    const entry = DayRecord(
      date: date,
      synced: true,
      messageCount: 1,
      highlight: true,
      overallScore: 88,
      intimacyScore: 86,
      emotionScore: 80,
      aiSummary: '私密摘要',
    );
    Future<void> render({bool hidden = false}) => tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: Scaffold(
          body: MemoryPage(days: const [entry], contentHidden: hidden),
        ),
      ),
    );
    await render();
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('memory-cover'))).width,
      86,
    );
    expect(find.text('11 月 21 日'), findsOneWidget);
    expect(find.text('私密摘要'), findsOneWidget);
    await render(hidden: true);
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    expect(find.text('私密摘要'), findsNothing);
    expect(find.text('已隐藏'), findsOneWidget);
    expect(find.text('内容已隐藏'), findsOneWidget);
  });

  testWidgets('缓存版本与时间墙一致时重新打开详情不请求网络', (tester) async {
    final storage = MemoryStorage();
    var requests = 0;
    final client = LingClient(
      baseUrl: 'https://fixture.test',
      token: 'fixture',
      storage: storage,
      httpClient: MockClient((_) async {
        requests++;
        return file('a123', '已缓存消息');
      }),
    );
    addTearDown(client.close);
    await client.dayFile(date);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: DayDetailScreen(
            record: const DayRecord(
              date: date,
              synced: true,
              messageCount: 1,
              fileHash: 'a123',
            ),
            client: client,
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('已缓存消息'), findsOneWidget);
    expect(requests, 1);
  });

  testWidgets('只有磨砂主题的界面材质使用背景模糊', (tester) async {
    Future<void> render(core.Theme theme) => tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(theme),
        home: const Scaffold(body: LingGlassPanel(child: Text('面板'))),
      ),
    );
    await render(core.Theme.PAPER_CALENDAR);
    expect(find.byType(BackdropFilter), findsNothing);
    await render(core.Theme.FROSTED_GLASS);
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);
  });
}
