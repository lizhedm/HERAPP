import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/detail/day_detail_page.dart';
import 'package:ling_app/detail/message_view.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/marks.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

const _line = ChatLine(
  id: 'one',
  time: '09:30',
  mine: true,
  kind: core.MessageType.TEXT,
  text: '早安',
);

const _record = DayRecord(
  date: '2026-11-21',
  synced: true,
  messageCount: 1,
  status: core.EvaluationStatus.SUCCESS,
  overallScore: 86,
  intimacyScore: 72,
  emotionScore: 81,
  emotionType: core.EmotionType.HAPPY,
  aiSummary: '一起安排周末',
);

const _stats = core.DayStats(
  messageCount: 1,
  charCount: 2,
  countBySide: {'me': 1, 'ta': 0},
  charsBySide: {'me': 2, 'ta': 0},
  firstMessageAt: 0,
  lastMessageAt: 0,
  segmentCount: 1,
  longestSegmentLength: 1,
  replyGapMedianSeconds: null,
  balance: null,
);

Future<void> _pumpDetail(
  WidgetTester tester, {
  DayRecord record = _record,
  bool hidden = false,
  String? today,
  List<ChatLine> lines = const [_line],
  VoidCallback? onEditSummary,
  VoidCallback? onEditNote,
  VoidCallback? onReevaluate,
  VoidCallback? onSyncDay,
  List<String> highlights = const [],
  Map<String, List<String>> observations = const {},
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: lingThemeData(core.Theme.PAPER_CALENDAR),
      home: Scaffold(
        body: DayDetailPage(
          record: record,
          lines: lines,
          stats: _stats,
          onBack: () {},
          contentHidden: hidden,
          today: today,
          onEditSummary: onEditSummary,
          onEditNote: onEditNote,
          onReevaluate: onReevaluate,
          onSyncDay: onSyncDay,
          highlights: highlights,
          observations: observations,
          onToggleFavorite: () {},
          onToggleHighlight: () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('点击对话流标题折叠和展开消息，小本本与亮点保持可见', (tester) async {
    await _pumpDetail(
      tester,
      record: _record.copyWith(note: '记得下周一起看电影'),
      highlights: const ['一起确定了周末安排'],
    );
    const title = ValueKey('conversation-fold');
    expect(find.byKey(title), findsOneWidget);
    expect(find.text('早安'), findsOneWidget);
    expect(find.text('记得下周一起看电影'), findsOneWidget);

    await tester.tap(find.byKey(title));
    await tester.pumpAndSettle();
    expect(find.text('早安'), findsNothing);
    expect(find.text('记得下周一起看电影'), findsOneWidget);
    expect(find.text('亮点 · 一起确定了周末安排'), findsOneWidget);

    await tester.tap(find.byKey(title));
    await tester.pumpAndSettle();
    expect(find.text('早安'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('无消息日仍展示小本本，内容隐藏时不泄露小本本', (tester) async {
    final empty = const DayRecord(
      date: '2026-11-21',
      synced: true,
      messageCount: 0,
    ).copyWith(note: '今天留下的私人小本本');
    await _pumpDetail(tester, record: empty, lines: const []);
    expect(find.text('今天留下的私人小本本'), findsOneWidget);

    await _pumpDetail(tester, record: empty, lines: const [], hidden: true);
    expect(find.text('今天留下的私人小本本'), findsNothing);
    await _pumpDetail(
      tester,
      record: _record.copyWith(note: '今天留下的私人小本本'),
      hidden: true,
    );
    expect(find.text('今天留下的私人小本本'), findsNothing);
  });

  testWidgets('日详情评估区展示总结、天气和情绪，操作收于页眉', (tester) async {
    await _pumpDetail(tester);
    expect(find.text('一起安排周末'), findsOneWidget);
    expect(find.byType(WeatherIcon), findsWidgets);
    expect(find.text(core.EmotionType.HAPPY.label), findsOneWidget);
    expect(find.byKey(const ValueKey('day-action-menu')), findsOneWidget);
    expect(find.text('编辑总结'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('日详情更多操作通过底部面板执行并关闭', (tester) async {
    var edits = 0;
    await _pumpDetail(tester, onEditSummary: () => edits++);
    await tester.tap(find.byKey(const ValueKey('day-action-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-actions-sheet')), findsOneWidget);
    for (final label in ['重新评估', '标记为高光', '编辑总结', '添加小本本', '收藏这一天']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('编辑总结'));
    await tester.pumpAndSettle();
    expect(edits, 1);
    expect(find.byKey(const ValueKey('day-actions-sheet')), findsNothing);
  });

  testWidgets('聊天不可见时操作面板只保留重评与收藏', (tester) async {
    await _pumpDetail(tester, hidden: true, onReevaluate: () {});
    await tester.tap(find.byKey(const ValueKey('day-action-menu')));
    await tester.pumpAndSettle();
    expect(find.text('重新评估'), findsOneWidget);
    expect(find.text('收藏这一天'), findsOneWidget);
    expect(find.text('标记为高光'), findsNothing);
    expect(find.text('编辑总结'), findsNothing);
    expect(find.text('添加小本本'), findsNothing);
  });

  testWidgets('互动统计展开后展示设计稿的十二项', (tester) async {
    await _pumpDetail(tester);
    await tester.tap(find.byKey(const ValueKey('stats-fold')));
    await tester.pumpAndSettle();
    for (final label in [
      '消息总条数',
      '中文总字数',
      '我的条数',
      'TA的条数',
      '我中文字数',
      'TA中文字数',
      '平均每条中文字数',
      '双方平均中文字数',
      '首末消息',
      '连续对话段数',
      '最长连续对话',
      '回复间隔中位数',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('已同步无消息只展示空态与编辑入口', (tester) async {
    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-21',
        synced: true,
        messageCount: 0,
      ),
      lines: const [],
      onEditSummary: () {},
      onEditNote: () {},
    );
    expect(find.text('这天没有聊天记录'), findsOneWidget);
    expect(find.text('该日期已同步，文件内消息为空'), findsOneWidget);
    expect(find.byKey(const ValueKey('day-scores')), findsNothing);
    expect(find.text('写一句话总结'), findsOneWidget);
    expect(find.text('添加小本本'), findsOneWidget);
    expect(find.text('同步这一天'), findsNothing);
  });

  testWidgets('未同步日提供单日同步入口', (tester) async {
    var syncs = 0;
    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-21',
        synced: false,
        messageCount: 0,
      ),
      lines: const [],
      onEditSummary: () {},
      onSyncDay: () => syncs++,
    );
    expect(find.text('这天还没有同步'), findsOneWidget);
    expect(find.text('该日期在服务端存在，本地尚未拉取'), findsOneWidget);
    expect(find.text('同步这一天'), findsOneWidget);
    await tester.tap(find.text('同步这一天'));
    expect(syncs, 1);
    expect(find.byKey(const ValueKey('day-scores')), findsNothing);
  });

  testWidgets('两种空态的更多操作与页面主按钮一致', (tester) async {
    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-21',
        synced: true,
        messageCount: 0,
      ),
      lines: const [],
      onEditSummary: () {},
      onEditNote: () {},
    );
    await tester.tap(find.byKey(const ValueKey('day-action-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-action-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-action-note')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-action-favorite')), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-20',
        synced: false,
        messageCount: 0,
      ),
      lines: const [],
      onEditSummary: () {},
      onSyncDay: () {},
    );
    await tester.tap(find.byKey(const ValueKey('day-action-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-action-sync')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-action-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('day-action-note')), findsNothing);
    expect(find.byKey(const ValueKey('day-action-favorite')), findsNothing);
  });

  testWidgets('评估中仍可查看对话但重评入口禁用', (tester) async {
    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-21',
        synced: true,
        messageCount: 1,
        status: core.EvaluationStatus.RUNNING,
      ),
      onReevaluate: () {},
    );
    expect(find.text('评估中…'), findsOneWidget);
    expect(find.text('早安'), findsOneWidget);
    expect(find.byKey(const ValueKey('evaluation-skeleton')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-action-menu')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.byKey(const ValueKey('day-action-reevaluate')))
          .enabled,
      isFalse,
    );
  });

  testWidgets('评估失败且无历史分数时显示结果空态', (tester) async {
    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-21',
        synced: true,
        messageCount: 1,
        status: core.EvaluationStatus.FAILED,
      ),
      onEditSummary: () {},
    );
    expect(find.text('本次没有评估结果'), findsOneWidget);
    expect(find.text('早安'), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-fold')), findsOneWidget);
  });

  testWidgets('当天进行中以服务端日期判断并禁用重评', (tester) async {
    await _pumpDetail(
      tester,
      record: const DayRecord(
        date: '2026-11-21',
        synced: true,
        messageCount: 1,
      ),
      today: '2026-11-21',
      onReevaluate: () {},
    );
    expect(find.text('今天还在进行中'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-action-menu')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.byKey(const ValueKey('day-action-reevaluate')))
          .enabled,
      isFalse,
    );
  });

  testWidgets('日详情只读内容展示观察分组', (tester) async {
    await _pumpDetail(
      tester,
      observations: const {
        '相处观察': ['一起决定周末路线'],
      },
    );
    expect(find.text('相处观察'), findsOneWidget);
    expect(find.text('一起决定周末路线'), findsOneWidget);
  });
}
