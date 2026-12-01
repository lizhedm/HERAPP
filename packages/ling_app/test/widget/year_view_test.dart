import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/timewall/marks.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

/// 2026 年的一组日期，覆盖评估成功、待重评、待评估与未同步。
List<DayRecord> sampleDays() => [
      day('2026-03-01', core.EvaluationStatus.SUCCESS, overall: 80, intimacy: 70, emotion: 60),
      day('2026-03-02', core.EvaluationStatus.STALE, overall: 90, intimacy: 80, emotion: 70),
      day('2026-03-03', core.EvaluationStatus.PENDING),
      day('2026-01-10', core.EvaluationStatus.SUCCESS, overall: 60, intimacy: 50, emotion: 40),
      day('2025-12-01', core.EvaluationStatus.SUCCESS, overall: 40, intimacy: 30, emotion: 20),
    ];

DayRecord day(
  String date,
  core.EvaluationStatus? status, {
  int? overall,
  int? intimacy,
  int? emotion,
  bool synced = true,
  int messageCount = 12,
  String? aiSummary = '今天聊了旅行计划。',
  String? userSummary,
  bool highlight = false,
  bool favorite = false,
  bool hasNote = false,
  core.EmotionType? emotionType = core.EmotionType.HAPPY,
  int? balance = 70,
}) {
  return DayRecord(
    date: date,
    synced: synced,
    messageCount: messageCount,
    status: status,
    overallScore: overall,
    emotionScore: emotion,
    intimacyScore: intimacy,
    balance: balance,
    emotionType: emotionType,
    aiSummary: aiSummary,
    userSummary: userSummary,
    highlight: highlight,
    favorite: favorite,
    hasNote: hasNote,
  );
}

Future<void> pumpWall(
  WidgetTester tester,
  List<DayRecord> days, {
  core.Theme theme = core.Theme.PAPER_CALENDAR,
  TimeWallRoute route = const TimeWallRoute.year(),
  core.CardState defaultCardState = core.CardState.COVER,
  VoidCallback? onOpenSettings,
}) {
  return tester.pumpWidget(MaterialApp(
    home: TimeWall(
      days: days,
      theme: theme,
      initialRoute: route,
      defaultCardState: defaultCardState,
      onOpenSettings: onOpenSettings,
    ),
  ));
}

void main() {
  // SYS-B-002 [P0] 年份卡片展示 5 项摘要且均分口径仅含已评估日期
  testWidgets('年份卡片摘要', (tester) async {
    await pumpWall(tester, sampleDays());

    expect(find.byKey(const ValueKey('year-card-2026')), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    // 2026 年有 1 月与 3 月两条记录月份，共 4 天。
    expect(find.text('有记录 2 个月 · 共 4 天'), findsOneWidget);
    // 均分只取 SUCCESS 与 STALE：(80+90+60)/3 = 76.67 → 77，(70+80+50)/3 = 66.67 → 67。
    expect(find.text('77'), findsWidgets);
    expect(find.text('67'), findsOneWidget);
    // 年视图不展示关系天气。
    expect(find.byType(WeatherIcon), findsNothing);

    await pumpWall(tester, [
      day('2026-04-01', core.EvaluationStatus.PENDING, aiSummary: null, emotionType: null, balance: null),
    ]);
    expect(find.text('--'), findsNWidgets(2));
  });

  // SYS-B-003 [P1] 年视图无同步记录时展示空状态并引导至设置页
  testWidgets('年视图空状态', (tester) async {
    var opened = false;
    await pumpWall(tester, const [], onOpenSettings: () => opened = true);

    expect(find.text('还没有同步任何聊天记录'), findsOneWidget);
    expect(find.textContaining('同步由配置驱动'), findsOneWidget);
    expect(find.text('去设置看看'), findsOneWidget);
    expect(find.text('立即同步'), findsNothing);

    await tester.tap(find.text('去设置看看'));
    await tester.pump();
    expect(opened, isTrue);
  });
}
