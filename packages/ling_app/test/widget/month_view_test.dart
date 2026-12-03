// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 实现一条用例时删除该条的 skip 参数。

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import 'year_view_test.dart';

void main() {
  // SYS-B-005 [P0] 月视图卡片主体切换两态，箭头进入日详情
  testWidgets('月视图卡片交互', (tester) async {
    final days = [
      day(
        '2026-03-01',
        core.EvaluationStatus.SUCCESS,
        overall: 80,
        intimacy: 70,
        emotion: 60,
      ),
      day(
        '2026-03-02',
        core.EvaluationStatus.SUCCESS,
        overall: 88,
        intimacy: 90,
        emotion: 82,
        userSummary: '用户改过的总结',
      ),
    ];
    await pumpWall(tester, days, route: const TimeWallRoute.month(2026, 3));

    final grid = tester.widget<GridView>(
      find.byKey(const ValueKey('day-grid')),
    );
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);

    // 顶部摘要：本月天气、平均总分、平均亲密度。
    expect(find.byKey(const ValueKey('month-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('month-weather')), findsOneWidget);
    expect(find.byKey(const ValueKey('month-overall')), findsOneWidget);
    expect(find.byKey(const ValueKey('month-intimacy')), findsOneWidget);

    // 进入时全部按默认卡片状态（封面）初始化。
    expect(find.byKey(const ValueKey('cover-face')), findsNWidgets(2));

    // 点击第一张卡片主体只切换这一张。
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-01')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-01-summary')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('day-card-2026-03-02-cover')),
      findsOneWidget,
    );

    // 再点一次回到封面。
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-01')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-01-cover')),
      findsOneWidget,
    );

    // 右下角箭头进入日详情，不改变卡片状态。
    await tester.drag(
      find.byKey(const ValueKey('day-grid')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('day-card-2026-03-02-cover')),
        matching: find.byKey(const ValueKey('detail-arrow')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-detail-2026-03-02')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-02-cover')),
      findsOneWidget,
    );
  });

  // SYS-B-006 [P1] 月视图顶部摘要在无评估时显示占位
  testWidgets('月视图无评估摘要', (tester) async {
    await pumpWall(tester, [
      day(
        '2026-03-01',
        core.EvaluationStatus.PENDING,
        aiSummary: null,
        emotionType: null,
        balance: null,
      ),
    ], route: const TimeWallRoute.month(2026, 3));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('month-averages')),
        matching: find.textContaining('--'),
      ),
      findsNWidgets(2),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('month-summary')),
        matching: find.byKey(const ValueKey('weather-PENDING')),
      ),
      findsNWidgets(2),
    );
  });

  // SYS-B-007 [P0] 点击年月文字返回月份选择页，左右箭头切换月份
  testWidgets('月视图月份切换', (tester) async {
    await pumpWall(
      tester,
      sampleDays(),
      route: const TimeWallRoute.month(2026, 3),
    );

    await tester.tap(find.text('2026 年 3 月'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-picker')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-view-2026-3')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('month-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-view-2026-4')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('month-prev')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-view-2026-3')), findsOneWidget);
  });

  // SYS-C-001 [P0] 封面态与总结态的内容分区
  testWidgets('日卡片两态内容', (tester) async {
    final record = day(
      '2026-03-01',
      core.EvaluationStatus.SUCCESS,
      overall: 86,
      intimacy: 88,
      emotion: 82,
      highlight: true,
      favorite: true,
      hasNote: true,
    );
    await pumpWall(tester, [record], route: const TimeWallRoute.month(2026, 3));

    final cover = find.byKey(const ValueKey('cover-face'));
    expect(cover, findsOneWidget);
    expect(
      find.descendant(
        of: cover,
        matching: find.byKey(const ValueKey('cover-date-chip')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: cover,
        matching: find.byKey(const ValueKey('cover-weather-chip')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: cover,
        matching: find.byKey(const ValueKey('emotion-dot')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('mark-highlight')), findsOneWidget);
    expect(find.byKey(const ValueKey('mark-favorite')), findsOneWidget);
    expect(find.byKey(const ValueKey('mark-note')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-01')));
    await tester.pump();
    expect(find.byKey(const ValueKey('summary-face')), findsOneWidget);
    expect(find.text('今天聊了旅行计划。'), findsOneWidget);
    expect(find.byKey(const ValueKey('source-ai')), findsNothing);

    final card = tester.widget<AspectRatio>(
      find
          .ancestor(
            of: find.byKey(const ValueKey('summary-face')),
            matching: find.byType(AspectRatio),
          )
          .first,
    );
    expect(card.aspectRatio, kDayCardAspectRatio);
  });

  // SYS-C-002 [P0] 未同步日与无消息日不参与两态切换
  testWidgets('未同步与无消息日', (tester) async {
    final days = [
      day(
        '2026-03-04',
        null,
        synced: false,
        messageCount: 0,
        aiSummary: null,
        emotionType: null,
        balance: null,
      ),
      day(
        '2026-03-05',
        null,
        synced: false,
        messageCount: 0,
        aiSummary: null,
        userSummary: '先写下来的总结',
        emotionType: null,
        balance: null,
      ),
      day(
        '2026-03-06',
        core.EvaluationStatus.PENDING,
        messageCount: 0,
        aiSummary: null,
        emotionType: null,
        balance: null,
      ),
    ];
    await pumpWall(tester, days, route: const TimeWallRoute.month(2026, 3));

    expect(find.byKey(const ValueKey('unsynced-summary')), findsOneWidget);
    expect(find.text('已编辑'), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('day-card-2026-03-04-unsynced')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(
      find.byKey(const ValueKey('day-grid')),
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('day-card-2026-03-04-unsynced')),
      findsOneWidget,
    );
    expect(find.text('未同步'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-04')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-04-unsynced')),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('day-card-2026-03-06-quiet')),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(
      find.byKey(const ValueKey('day-grid')),
      const Offset(0, 800),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-06-quiet')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('quiet-card')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-06')));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('day-card-2026-03-06-quiet')),
      findsOneWidget,
    );

    // 无消息日的箭头仍进入日详情。
    await tester.drag(
      find.byKey(const ValueKey('day-grid')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('day-card-2026-03-06-quiet')),
        matching: find.byKey(const ValueKey('detail-arrow')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-detail-2026-03-06')), findsOneWidget);
  });

  // SYS-C-003 [P0] 总结为空与内容隐藏的文案
  testWidgets('总结空态与隐藏', (tester) async {
    await pumpWall(
      tester,
      [
        day(
          '2026-03-07',
          core.EvaluationStatus.FAILED,
          aiSummary: null,
          emotionType: null,
        ),
        DayRecord(
          date: '2026-03-08',
          synced: true,
          messageCount: 12,
          status: core.EvaluationStatus.SUCCESS,
          overallScore: 80,
          emotionScore: 70,
          intimacyScore: 60,
          balance: 70,
          emotionType: core.EmotionType.HAPPY,
          aiSummary: '不该被看见的总结',
          hidden: true,
        ),
      ],
      route: const TimeWallRoute.month(2026, 3),
      defaultCardState: core.CardState.SUMMARY,
    );

    expect(find.text('总结生成失败'), findsOneWidget);
    expect(find.text('可重试'), findsOneWidget);
    expect(find.text('内容已隐藏'), findsOneWidget);
    expect(find.text('不该被看见的总结'), findsNothing);
  });

  // SYS-C-004 [P1] 待重评卡片沿用上次评估并带待重评标记
  testWidgets('待重评标记', (tester) async {
    await pumpWall(tester, [
      day(
        '2026-03-02',
        core.EvaluationStatus.STALE,
        overall: 90,
        intimacy: 80,
        emotion: 70,
      ),
    ], route: const TimeWallRoute.month(2026, 3));
    expect(find.byKey(const ValueKey('mark-stale')), findsOneWidget);
    expect(find.byKey(const ValueKey('cover-face')), findsOneWidget);
  });

  // SYS-C-005 [P1] 长按弹出动作面板，三项操作对未同步日可用
  testWidgets('长按动作面板', (tester) async {
    await pumpWall(tester, [
      day(
        '2026-03-04',
        null,
        synced: false,
        messageCount: 0,
        aiSummary: null,
        emotionType: null,
        balance: null,
      ),
    ], route: const TimeWallRoute.month(2026, 3));
    await tester.longPress(
      find.byKey(const ValueKey('day-card-body-2026-03-04')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('day-card-actions')), findsOneWidget);
    expect(find.text('收藏'), findsOneWidget);
    expect(find.text('编辑总结'), findsOneWidget);
    expect(find.text('添加小本本'), findsOneWidget);
  });
}
