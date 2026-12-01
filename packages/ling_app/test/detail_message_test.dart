import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/detail/day_detail_loader.dart';
import 'package:ling_app/detail/day_detail_page.dart';
import 'package:ling_app/detail/message_view.dart';
import 'package:ling_app/detail/native_message_bubble.dart';
import 'package:ling_app/design/design_surface.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

DayMessageDto msg(
  String id,
  String sender,
  String type,
  String content, {
  String time = '2026-11-21T03:15:00Z',
}) {
  return DayMessageDto(
    id: id,
    senderId: sender,
    timestamp: time,
    type: type,
    content: content,
  );
}

const _exportedQuote = '''
<?xml version="1.0"?>
<msg><appmsg><title>收到 &amp; 明天见</title><type>57</type>
<refermsg><type>1</type><displayname><![CDATA[小林 & 朋友]]></displayname>
<content>先看 A &lt; B</content><msgsource /></refermsg>
<appattach><cdnattachurl /></appattach></appmsg><commenturl /></msg>
''';

void main() {
  test('TA 视角把聊天记录中的 ta 识别为我', () {
    const message = DayMessageDto(
      id: 'a',
      senderId: 'ta',
      timestamp: '2026-11-02T08:00:00Z',
      type: 'TEXT',
      content: '你好',
    );
    expect(presentMessage(message, perspective: 'ta').mine, isTrue);
    expect(presentMessage(message, perspective: 'me').mine, isFalse);
  });
  if (kIsWeb) {
    testWidgets('Web 日详情加载 D1a 和 D1b 的消息结构', (tester) async {
      final samples = {
        'TEXT': _exportedQuote,
        'IMAGE': '<msg><img cdnthumbwidth="1080" cdnthumbheight="1440"/></msg>',
        'VOICE': '<msg><voicemsg voicelength="7000"/></msg>',
        'VIDEO': '<msg><videomsg playlength="48"/></msg>',
        'STICKER': '<msg><emoji desc="fixture"/></msg>',
        'LINK': '<msg><appmsg><title>测试地点</title><url>https://example.test</url></appmsg></msg>',
        'FILE': '<msg><appmsg><title>测试文档</title><appattach><totallen>14000</totallen></appattach></appmsg></msg>',
        'LOCATION': '<msg><location poiname="测试地点" label="测试地址"/></msg>',
        'TRANSFER': '<msg><appmsg><wcpayinfo><feedesc>￥20</feedesc><paysubtype>1</paysubtype></wcpayinfo></appmsg></msg>',
        'RED_PACKET': '<msg><appmsg><title>微信红包</title></appmsg></msg>',
        'CALL': '<voipmsg><VoIPBubbleMsg><msg>通话时长 17:09</msg><room_type>1</room_type></VoIPBubbleMsg></voipmsg>',
        'SYSTEM':
            '<sysmsg><revokemsg><content>撤回一条消息</content></revokemsg></sysmsg>',
        'OTHER': '<msg/>',
      };
      final lines = [
        for (final (index, entry) in samples.entries.indexed)
          presentMessage(
            msg('$index', index.isEven ? 'me' : 'ta', entry.key, entry.value),
          ),
        presentMessage(msg('broken', 'me', 'VIDEO', '<msg><videomsg>')),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: lingThemeData(core.Theme.PAPER_CALENDAR),
          home: Scaffold(
            body: DayDetailPage(
              record: DayRecord(
                date: '2026-11-21',
                synced: true,
                messageCount: lines.length,
              ),
              lines: lines,
              stats: const core.StatsService().compute([], sides: ('me', 'ta')),
              onBack: () {},
            ),
          ),
        ),
      );
      final html = tester
          .widget<DesignSurface>(find.byType(DesignSurface))
          .page
          .html;
      expect(
        html,
        contains(
          '<span class="q-bar"><b>小林 &amp; 朋友</b><em>先看 A &lt; B</em></span>',
        ),
      );
      expect(html, contains('<span class="q-tx">收到 &amp; 明天见</span>'));
      expect(html, contains('class="bub media image"'));
      expect(html, contains('class="bub media video"'));
      expect(html, contains('<em class="num">▶ 0:48</em>'));
      expect(html, contains('class="bub voice"'));
      expect(html, contains('class="bub sticker"'));
      for (final title in ['链接', '文件', '位置', '转账', '红包']) {
        expect(html, contains('<span class="mc-k">$title</span>'));
      }
      expect(html, contains('视频通话 · 通话时长 17:09'));
      expect(html, contains('<p class="sysline">撤回一条消息</p>'));
      expect(html, contains('<div class="bub unsupported">暂不支持展示这条消息</div>'));
      expect(html, isNot(contains('https://example.test')));
    });
  }

  test('真实导出结构的 TEXT 引用支持自闭合节点、CDATA 和 XML 实体', () {
    final line = presentMessage(msg('a', 'ta', 'TEXT', _exportedQuote));
    expect(line.text, '收到 & 明天见');
    expect(line.quote, '小林 & 朋友：先看 A < B');
  });

  test('引用转义的图片 XML 时只展示类型占位', () {
    const content = '''
<msg><appmsg><title><![CDATA[这张照片很好看]]></title><type>57</type>
<refermsg><type>3</type><content>&lt;msg&gt;&lt;img cdnthumburl="fixture"/&gt;&lt;/msg&gt;</content></refermsg>
</appmsg></msg>''';
    final line = presentMessage(msg('b', 'me', 'TEXT', content));
    expect(line.text, '这张照片很好看');
    expect(line.quote, '[图片]');
  });

  test('长文本引用保留完整内容，普通文本可包含尖括号', () {
    final summary = '𠮷' * 45;
    final content =
        '<msg><appmsg><title>好</title>'
        '<refermsg><content>$summary</content></refermsg></appmsg></msg>';
    final line = presentMessage(msg('c', 'me', 'TEXT', content));
    expect(line.quote, summary);
    expect(
      presentMessage(msg('d', 'me', 'TEXT', '用 <div> 写个例子')).text,
      '用 <div> 写个例子',
    );
  });

  testWidgets('原生引用气泡完整展开长文本', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final quotedText = '这是一段需要完整显示的原始引用消息内容，' * 8;
    final line = presentMessage(
      msg(
        'long-quote',
        'me',
        'TEXT',
        '<msg><appmsg><title>收到</title><refermsg><type>1</type>'
            '<content>$quotedText</content></refermsg></appmsg></msg>',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: ListView(children: [NativeMessageBubble(line: line)]),
        ),
      ),
    );
    expect(find.text(quotedText), findsOneWidget);
    expect(tester.getSize(find.text(quotedText)).height, greaterThan(50));
    expect(tester.takeException(), isNull);
  });

  test('微信自闭合媒体标签保留相应的尺寸、时长和地址', () {
    final image = presentMessage(
      msg(
        'a',
        'ta',
        'IMAGE',
        '<msg><img cdnthumbwidth="1080" cdnthumbheight="1440"/></msg>',
      ),
    );
    expect((image.text, image.meta), ('图片', '1080 × 1440'));
    final location = presentMessage(
      msg(
        'b',
        'ta',
        'LOCATION',
        '<msg><location poiname="A &amp; B" label="测试地址" x="1" y="2"/></msg>',
      ),
    );
    expect((location.text, location.meta), ('A & B', '测试地址'));
    final video = presentMessage(
      msg('c', 'ta', 'VIDEO', '<msg><videomsg /></msg>'),
    );
    expect((video.text, video.meta), ('视频', null));
  });

  test('日详情只统计解码后的回复正文', () async {
    final client = LingClient(
      baseUrl: 'http://example.test',
      token: 't',
      httpClient: _Scripted({
        '/v1/days/2026-11-21': jsonEncode({
          'messages': [
            {
              'id': 'a',
              'senderId': 'ta',
              'timestamp': '2026-11-21T01:01:00Z',
              'type': 'TEXT',
              'content': _exportedQuote,
            },
          ],
        }),
      }),
    );
    final detail = await DayDetailLoader(client).load('2026-11-21');
    expect(detail.stats.charCount, '收到 & 明天见'.runes.length);
  });

  test('各消息类型取出可展示正文，不回退成 XML', () {
    expect(presentMessage(msg('1', 'me', 'TEXT', '今晚见')).text, '今晚见');

    final quoted = presentMessage(
      msg(
        '2',
        'ta',
        'TEXT',
        '<msg><title>好的</title><refermsg><displayname>我</displayname><content>${'很长的引用' * 12}</content></refermsg></msg>',
      ),
    );
    expect(quoted.text, '好的');
    expect(quoted.quote, startsWith('我：'));
    expect(quoted.quote, '我：${'很长的引用' * 12}');

    final image = presentMessage(
      msg(
        '3',
        'ta',
        'IMAGE',
        '<msg><img cdnthumbwidth="120" cdnthumbheight="80"></img></msg>',
      ),
    );
    expect(image.text, '图片');
    expect(image.meta, '120 × 80');

    expect(
      presentMessage(
        msg(
          '4',
          'me',
          'VOICE',
          '<msg><voicemsg voicelength="12500"></voicemsg></msg>',
        ),
      ).meta,
      '0:13',
    );
    expect(
      presentMessage(
        msg(
          '5',
          'me',
          'LINK',
          '<msg><appmsg><title>当前版本不支持展示该内容</title></appmsg></msg>',
        ),
      ).text,
      '链接 · 当前无法展示内容',
    );
    expect(
      presentMessage(
        msg(
          '6',
          'ta',
          'TRANSFER',
          '<msg><feedesc>¥20.00</feedesc><paysubtype>3</paysubtype></msg>',
        ),
      ).meta,
      '已收款',
    );
    expect(
      presentMessage(msg('7', 'me', 'RED_PACKET', '<msg></msg>')).text,
      '微信红包',
    );
    expect(
      presentMessage(
        msg(
          '8',
          'ta',
          'CALL',
          '<msg><room_type>0</room_type><msg>已取消</msg></msg>',
        ),
      ).text,
      '语音通话 · 已取消',
    );
    expect(
      presentMessage(
        msg(
          '9',
          'system',
          'SYSTEM',
          '<sysmsg><content>你撤回了一条消息</content></sysmsg>',
        ),
      ).text,
      '你撤回了一条消息',
    );
    expect(
      presentMessage(msg('10', 'me', 'TEXT', '<msg><title>坏掉了')).text,
      '暂不支持展示这条消息',
    );
  });

  test('日文件转成展示行与互动统计', () async {
    final client = LingClient(
      baseUrl: 'http://example.test',
      token: 't',
      httpClient: _Scripted({
        '/v1/days/2026-11-21':
            '''
{"messages":[
 {"id":"a","senderId":"me","timestamp":${DateTime.utc(2026, 11, 21, 1).millisecondsSinceEpoch},"type":"TEXT","content":"早"},
 {"id":"b","senderId":"ta","timestamp":"2026-11-21T01:01:00Z","type":"TEXT","content":"早呀"},
 {"id":"c","senderId":"me","timestamp":"2026-11-21T01:02:00Z","type":"TEXT","content":"吃饭"},
 {"id":"d","senderId":"ta","timestamp":"2026-11-21T01:03:00Z","type":"TEXT","content":"好"}
]}''',
      }),
    );
    final detail = await DayDetailLoader(client).load('2026-11-21');
    expect(detail.lines, hasLength(4));
    expect(detail.stats.messageCount, 4);
    expect(detail.stats.balance, isNotNull);
  });

  testWidgets('日详情展示分数、折叠统计与左右气泡', (tester) async {
    final record = DayRecord(
      date: '2026-11-21',
      synced: true,
      messageCount: 2,
      status: core.EvaluationStatus.SUCCESS,
      overallScore: 86,
      intimacyScore: 70,
      emotionScore: 80,
    );
    const stats = core.DayStats(
      messageCount: 2,
      charCount: 4,
      countBySide: {'me': 1, 'ta': 1},
      charsBySide: {'me': 2, 'ta': 2},
      firstMessageAt: 0,
      lastMessageAt: 60,
      segmentCount: 1,
      longestSegmentLength: 2,
      replyGapMedianSeconds: 60,
      balance: 50,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: DayDetailPage(
            record: record,
            stats: stats,
            onBack: () {},
            lines: [
              presentMessage(msg('a', 'me', 'TEXT', '今晚见')),
              presentMessage(msg('b', 'ta', 'TEXT', '好')),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('day-detail-date')), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('今晚见'), findsOneWidget);
    expect(find.text('消息总条数'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('stats-fold')));
    await tester.pumpAndSettle();
    expect(find.text('消息总条数'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
  });

  testWidgets('原生日详情区分媒体占位、语音和文件卡片', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: DayDetailPage(
            record: const DayRecord(
              date: '2026-11-21',
              synced: true,
              messageCount: 4,
            ),
            stats: const core.StatsService().compute([], sides: ('me', 'ta')),
            onBack: () {},
            lines: [
              presentMessage(
                msg(
                  'image',
                  'ta',
                  'IMAGE',
                  '<msg><img cdnthumbwidth="1080" cdnthumbheight="1440"/></msg>',
                ),
              ),
              presentMessage(
                msg(
                  'voice',
                  'me',
                  'VOICE',
                  '<msg><voicemsg voicelength="7000"/></msg>',
                ),
              ),
              presentMessage(
                msg('sticker', 'ta', 'STICKER', '<msg><emoji/></msg>'),
              ),
              presentMessage(
                msg(
                  'file',
                  'me',
                  'FILE',
                  '<msg><appmsg><title>测试文档</title><appattach><totallen>14000</totallen></appattach></appmsg></msg>',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final image = find.byKey(const ValueKey('media-image'));
    expect(tester.getSize(image), const Size(168, 112));
    expect(
      tester.getSize(find.byKey(const ValueKey('sticker-sticker'))),
      const Size(72, 72),
    );
    expect(find.text('0:07'), findsOneWidget);
    expect(find.text('测试文档'), findsOneWidget);
    expect(find.text('文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('长对话按需构建并能滚动到最后一条', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: DayDetailPage(
            record: const DayRecord(
              date: '2026-11-21',
              synced: true,
              messageCount: 500,
            ),
            stats: const core.StatsService().compute([], sides: ('me', 'ta')),
            onBack: () {},
            lines: [
              for (var i = 0; i < 500; i++)
                presentMessage(
                  msg('$i', i.isEven ? 'me' : 'ta', 'TEXT', '消息 $i'),
                ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(NativeMessageBubble).evaluate().length, lessThan(40));
    await tester.scrollUntilVisible(find.text('消息 499'), 1600, maxScrolls: 50);
    expect(find.text('消息 499'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final theme in core.Theme.values) {
    testWidgets('原生消息在 ${theme.name} 手机布局中展示引用、卡片和降级内容', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final samples = <(String, String, String)>[
        ('TEXT', _exportedQuote, '收到 & 明天见'),
        ('VIDEO', '<msg><videomsg playlength="48"/></msg>', '▶ 0:48'),
        (
          'LINK',
          '<msg><appmsg><title>很长的链接标题很长的链接标题很长的链接标题</title></appmsg></msg>',
          '链接',
        ),
        (
          'LOCATION',
          '<msg><location poiname="测试地点" label="测试地址"/></msg>',
          '位置',
        ),
        (
          'TRANSFER',
          '<msg><appmsg><wcpayinfo><feedesc>￥20</feedesc><paysubtype>1</paysubtype></wcpayinfo></appmsg></msg>',
          '转账',
        ),
        ('RED_PACKET', '<msg><appmsg><title>微信红包</title></appmsg></msg>', '红包'),
        (
          'CALL',
          '<voipmsg><VoIPBubbleMsg><msg>通话时长 17:09</msg><room_type>1</room_type></VoIPBubbleMsg></voipmsg>',
          '视频通话 · 通话时长 17:09',
        ),
        (
          'SYSTEM',
          '<sysmsg><revokemsg><content>撤回一条消息</content></revokemsg></sysmsg>',
          '撤回一条消息',
        ),
        ('OTHER', '<msg/>', '其他消息'),
        ('VIDEO', '<msg><videomsg>', '暂不支持展示这条消息'),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: lingThemeData(theme),
          home: Scaffold(
            body: DayDetailPage(
              record: DayRecord(
                date: '2026-11-21',
                synced: true,
                messageCount: samples.length,
              ),
              stats: const core.StatsService().compute([], sides: ('me', 'ta')),
              onBack: () {},
              lines: [
                for (final (i, sample) in samples.indexed)
                  presentMessage(
                    msg('$i', i.isEven ? 'me' : 'ta', sample.$1, sample.$2),
                  ),
              ],
            ),
          ),
        ),
      );
      for (final (i, sample) in samples.indexed) {
        final content = sample.$1 == 'CALL'
            ? find.textContaining(sample.$3)
            : find.text(sample.$3);
        await tester.scrollUntilVisible(find.byKey(ValueKey('line-$i')), 200);
        expect(content, findsOneWidget, reason: sample.$1);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('没有消息时给出空状态', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: DayDetailPage(
            record: const DayRecord(
              date: '2026-11-14',
              synced: true,
              messageCount: 0,
            ),
            stats: const core.DayStats(
              messageCount: 0,
              charCount: null,
              countBySide: {},
              charsBySide: {},
              firstMessageAt: null,
              lastMessageAt: null,
              segmentCount: null,
              longestSegmentLength: null,
              replyGapMedianSeconds: null,
              balance: null,
            ),
            onBack: () {},
            lines: const [],
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('day-empty')), findsOneWidget);
  });
}

class _Scripted extends Fake implements http.Client {
  _Scripted(this.bodies);
  final Map<String, String> bodies;

  @override
  Future<http.Response> get(Uri url, {Map<String, String>? headers}) async {
    final body = bodies[url.path];
    if (body == null) return http.Response('missing', 404);
    return http.Response.bytes(utf8.encode(body), 200);
  }

  @override
  void close() {}
}
