import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/edit/day_edit.dart';
import 'package:ling_app/edit/day_user_data.dart';
import 'package:ling_app/memory/memory_page.dart';
import 'package:ling_app/prefs/preference_page.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/trend/trend_page.dart';
import 'package:ling_app/trend/trend_chart.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

DayRecord day(
  String date, {
  int? overall,
  int? emotion,
  int? intimacy,
  bool highlight = false,
}) => DayRecord(
  date: date,
  synced: true,
  messageCount: 6,
  status: core.EvaluationStatus.SUCCESS,
  overallScore: overall,
  emotionScore: emotion,
  intimacyScore: intimacy,
  emotionType: core.EmotionType.HAPPY,
  aiSummary: 'AI 总结',
  highlight: highlight,
);

void main() {
  test('用户编辑覆盖收藏、总结与小本本，并保留高光删除标记', () {
    final record = day(
      '2026-11-02',
      overall: 92,
      emotion: 90,
      intimacy: 90,
      highlight: true,
    );
    final data = DayUserData(
      favorite: true,
      userSummary: '改过的总结',
      note: '记得回消息',
      highlightDeleted: true,
    );
    final applied = data.apply(record);
    expect(applied.favorite, isTrue);
    expect(applied.displaySummary, '改过的总结');
    expect(applied.hasNote, isTrue);
    expect(applied.highlight, isFalse);

    final manual = DayUserData(manualHighlight: true);
    expect(manual.apply(record.copyWith(highlight: false)).highlight, isTrue);
  });

  testWidgets('长按收藏立即生效，内容隐藏时不提供编辑入口', (tester) async {
    DayRecord? saved;
    final record = day('2026-11-02', overall: 80, emotion: 70, intimacy: 60);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWall(
          days: [record],
          theme: core.Theme.PAPER_CALENDAR,
          onDayChanged: (value) => saved = value,
          initialRoute: TimeWallRoute.month(2026, 11),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(
      find.byKey(const ValueKey('day-card-2026-11-02-cover')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('action-summary')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('action-favorite')));
    await tester.pumpAndSettle();
    expect(saved?.favorite, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWall(
          days: [record],
          theme: core.Theme.PAPER_CALENDAR,
          contentHidden: true,
          initialRoute: TimeWallRoute.month(2026, 11),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(
      find.byKey(const ValueKey('day-card-2026-11-02-cover')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('action-summary')), findsNothing);
    expect(find.byKey(const ValueKey('action-favorite')), findsOneWidget);
  });

  testWidgets('本机关闭可见性后，月视图的总结卡片只显示占位文案', (tester) async {
    final record = day(
      '2026-11-02',
      overall: 80,
      emotion: 70,
      intimacy: 60,
    ).copyWith(userSummary: '这条总结应当隐藏');
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWall(
          days: [record],
          theme: core.Theme.PAPER_CALENDAR,
          defaultCardState: core.CardState.SUMMARY,
          contentHidden: true,
          initialRoute: const TimeWallRoute.month(2026, 11),
        ),
      ),
    );
    expect(find.text('内容已隐藏'), findsOneWidget);
    expect(find.text('这条总结应当隐藏'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-11-02')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('day-card-2026-11-02-cover')),
      findsOneWidget,
    );
  });

  testWidgets('总结超过 120 字禁用保存并提示，未保存返回需确认', (tester) async {
    String? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TextEditPage(
          title: '编辑总结',
          initial: '原来的',
          limit: 120,
          limitHint: '总结不超过 120 字',
          abandonPrompt: '总结尚未保存，确认放弃修改？',
          restoreText: 'AI 原文',
          onSave: (value) => saved = value,
        ),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('edit-field')), '字' * 121);
    await tester.pump();
    expect(find.text('总结不超过 120 字'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('edit-save')))
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byKey(const ValueKey('edit-field')), '改了一句');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('edit-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('abandon-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('abandon-keep')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-save')));
    await tester.pumpAndSettle();
    expect(saved, '改了一句');
  });

  testWidgets('趋势点按粒度跳转，日历格子打开当天', (tester) async {
    String? openedDay;
    String? openedWeek;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: TrendPage(
            days: [day('2026-11-02', overall: 80, emotion: 70, intimacy: 60)],
            initialGrain: core.TrendGranularity.WEEK,
            onOpenDay: (date) => openedDay = date,
            onOpenWeek: (date) => openedWeek = date,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('grain-MONTH')));
    await tester.pumpAndSettle();
    final monthsBack =
        (DateTime.now().year - 2026) * 12 + DateTime.now().month - 11;
    for (var i = 0; i < monthsBack; i++) {
      await tester.tap(find.byKey(const ValueKey('trend-prev')));
      await tester.pump();
    }
    final chart = find.byType(TrendChart).first;
    await tester.ensureVisible(chart);
    final rect = tester.getRect(chart);
    await tester.tapAt(Offset(rect.left + 49, rect.center.dy));
    await tester.pump();
    await tester.tap(find.byTooltip('查看对应周期').first);
    await tester.pump();
    expect(openedWeek, '2026-11-02');

    await tester.tap(find.byKey(const ValueKey('trend-tab-情绪日历')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('emotion-cell-2026-11-02')));
    await tester.pump();
    expect(openedDay, '2026-11-02');
  });

  testWidgets('高光条目在内容隐藏时不展示总结', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: MemoryPage(
            days: [day('2026-11-02', overall: 92, emotion: 90, intimacy: 90)],
            contentHidden: true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    expect(find.text('内容已隐藏'), findsOneWidget);
    expect(find.textContaining('AI 总结'), findsNothing);
  });

  testWidgets('喜好长按可删除，礼物状态改为已送出写入今天', (tester) async {
    final store = PreferenceStore(
      LingClient(
        baseUrl: 'http://backend.test',
        token: 'token',
        httpClient: MockClient(
          (request) async => http.Response('{"results":[]}', 200),
        ),
      ),
    );
    store.preferences.add(PreferenceItem(id: 'p1', name: '草莓', updatedAt: 1));
    store.gifts.add(GiftItem(id: 'g1', name: '围巾', updatedAt: 1));
    store.markLoaded();
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(body: PreferencePage(store: store)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(const ValueKey('pref-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pref-action-delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('delete-dialog')), findsOneWidget);
    expect(find.text('删除后不可恢复，确认删除「草莓」？'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-confirm')));
    await tester.pumpAndSettle();
    expect(store.preferences.single.deleted, isTrue);

    await tester.tap(find.byKey(const ValueKey('pref-tab-礼物')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const ValueKey('gift-g1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('gift-action-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('gift-status-GIVEN')));
    await tester.pumpAndSettle();
    expect(store.gifts.single.status, core.GiftStatus.GIVEN);
    expect(store.gifts.single.givenDate, isNotNull);
  });

  testWidgets('设置说明页包含可见性与封面规则', (tester) async {
    final view = tester.view;
    view.physicalSize = const Size(800, 1600);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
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
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-隐私说明')));
    await tester.pumpAndSettle();
    expect(find.textContaining('回写队列中尚未提交的编辑会随缓存一起丢失'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-封面与天气规则')));
    await tester.pumpAndSettle();
    expect(find.textContaining('暖黄系'), findsOneWidget);
  });
}
