import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/detail/day_detail_page.dart';
import 'package:ling_app/detail/message_view.dart';
import 'package:ling_app/gate/password_gate.dart';
import 'package:ling_app/prefs/preference_filter.dart';
import 'package:ling_app/prefs/preference_page.dart';
import 'package:ling_app/prefs/preference_store.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/settings/settings_page.dart';
import 'package:ling_app/settings/visibility.dart';
import 'package:ling_app/shell/app_shell.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/timewall/time_wall_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2026, 11, 26, 8);

  testWidgets('无本机存储时也通过 TA 门禁进入 TA 视角', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final client = LingClient(
      baseUrl: 'http://fixture',
      token: 't',
      httpClient: MockClient((request) async {
        if (request.url.path == '/v1/gate/session') {
          return http.Response(
            '{"perspective":"ta","sessionToken":"ta-session"}',
            200,
          );
        }
        return http.Response(switch (request.url.path) {
          '/v1/manifest' => '{"today":"2026-11-29","days":[]}',
          '/v1/evaluations' => '{"evaluations":[]}',
          '/v1/covers' => '{"covers":[]}',
          _ => '{"records":[]}',
        }, 200);
      }),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: TimeWallScreen(
          baseUrl: 'http://fixture',
          token: 't',
          client: client,
        ),
      ),
    );
    for (
      var attempt = 0;
      attempt < 20 &&
          find.byKey(const ValueKey('gate-password')).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('gate-password')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('gate-password')),
      '960928',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('gate-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(client.perspective, 'ta');
    expect(find.byKey(const ValueKey('password-gate')), findsNothing);
  });

  test('连续错误 5 次锁定 60 秒，前台保持解锁，后台十分钟后锁定', () {
    final gate = PasswordGate();
    for (var i = 0; i < 4; i++) {
      expect(gate.submit('nope', now: now), isFalse);
      expect(gate.lockedUntil, isNull);
    }
    expect(gate.submit('nope', now: now), isFalse);
    expect(gate.lockedUntil, now.add(const Duration(seconds: 60)));
    expect(gate.secondsLeft(now.add(const Duration(seconds: 30))) > 0, isTrue);
    // 锁定期间即使密码正确也不放行。
    expect(
      gate.submit(
        PasswordGate.defaultPassword,
        now: now.add(const Duration(seconds: 30)),
      ),
      isFalse,
    );

    final after = PasswordGate();
    expect(after.submit(PasswordGate.defaultPassword, now: now), isTrue);
    expect(after.withinGraceAt(now.add(const Duration(hours: 3))), isTrue);
    after.backgrounded(now: now.add(const Duration(hours: 3)));
    expect(
      after.resumed(now: now.add(const Duration(hours: 3, minutes: 9))),
      isTrue,
    );
    expect(after.withinGrace, isTrue);
    after.backgrounded(now: now.add(const Duration(hours: 4)));
    expect(
      after.resumed(now: now.add(const Duration(hours: 4, minutes: 10))),
      isFalse,
    );
    expect(after.withinGrace, isFalse);
    after.lock();
    expect(after.unlockedUntil, isNull);
  });

  testWidgets('门禁页错误提示与锁定倒计时', (tester) async {
    final gate = PasswordGate(
      maxFailures: 2,
      lockFor: const Duration(seconds: 60),
    );
    var unlocked = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: PasswordGatePage(gate: gate, onUnlocked: () => unlocked = true),
      ),
    );

    await tester.enterText(find.byKey(const ValueKey('gate-password')), 'bad');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('gate-submit')));
    await tester.pump();
    expect(find.byKey(const ValueKey('gate-error')), findsOneWidget);
    expect(unlocked, isFalse);

    await tester.enterText(find.byKey(const ValueKey('gate-password')), 'bad');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('gate-submit')));
    await tester.pump();
    expect(find.byKey(const ValueKey('gate-locked')), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('gate-submit')))
          .onPressed,
      isNull,
    );

    await tester.enterText(
      find.byKey(const ValueKey('gate-password')),
      PasswordGate.defaultPassword,
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('gate-submit')));
    await tester.pump();
    expect(unlocked, isFalse);
  });

  testWidgets('正确密码进入，锁定后回到门禁', (tester) async {
    final gate = PasswordGate();
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: _GateHost(gate: gate),
      ),
    );
    expect(find.byKey(const ValueKey('password-gate')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('gate-password')),
      PasswordGate.defaultPassword,
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('gate-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bottom-nav')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('settings-page')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-lock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('password-gate')), findsOneWidget);
  });

  testWidgets('内容密码错误不改变可见性，通过后可设为不可见', (tester) async {
    final visibility = ContentVisibility();
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: VisibilityCheckPage(visibility: visibility),
      ),
    );

    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('visibility-submit')))
          .onPressed,
      isNull,
    );
    await tester.enterText(
      find.byKey(const ValueKey('visibility-password')),
      'bad',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('visibility-submit')));
    await tester.pump();
    expect(find.byKey(const ValueKey('visibility-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('visibility-check')), findsOneWidget);
    expect(visibility.hidden, isFalse);

    await tester.enterText(
      find.byKey(const ValueKey('visibility-password')),
      PasswordGate.defaultPassword,
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('visibility-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('visibility-switch')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('visibility-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('隐藏聊天记录？'), findsOneWidget);
    expect(visibility.hidden, isFalse);
    await tester.tap(find.text('确认隐藏'));
    await tester.pumpAndSettle();
    expect(visibility.hidden, isTrue);
  });

  testWidgets('内容不可见时日详情保留分数和互动统计，隐藏消息', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: DayDetailPage(
          record: DayRecord(
            date: '2026-11-21',
            synced: true,
            messageCount: 2,
            status: core.EvaluationStatus.SUCCESS,
            overallScore: 80,
            emotionScore: 70,
            intimacyScore: 60,
          ),
          lines: const [
            ChatLine(
              id: 'a',
              text: '秘密内容',
              time: '08:00',
              kind: core.MessageType.TEXT,
              mine: true,
            ),
          ],
          stats: const core.DayStats(
            messageCount: 2,
            charCount: 4,
            countBySide: {'me': 2},
            charsBySide: {'me': 4},
            firstMessageAt: null,
            lastMessageAt: null,
            segmentCount: 1,
            longestSegmentLength: 2,
            replyGapMedianSeconds: null,
            balance: 50,
          ),
          onBack: () {},
          contentHidden: true,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('content-hidden')), findsOneWidget);
    expect(find.byKey(const ValueKey('score-总分')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-fold')), findsOneWidget);
    expect(find.text('秘密内容'), findsNothing);
  });

  testWidgets('聊天中的另一位使用 TA 称呼', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: DayDetailPage(
          record: const DayRecord(
            date: '2026-11-21',
            synced: true,
            messageCount: 1,
          ),
          lines: const [
            ChatLine(
              id: 'a',
              text: '你好',
              time: '08:00',
              kind: core.MessageType.TEXT,
              mine: false,
            ),
          ],
          stats: const core.DayStats(
            messageCount: 1,
            charCount: 2,
            countBySide: {'me': 0, 'ta': 1},
            charsBySide: {'me': 0, 'ta': 2},
            firstMessageAt: null,
            lastMessageAt: null,
            segmentCount: 1,
            longestSegmentLength: 1,
            replyGapMedianSeconds: null,
            balance: null,
          ),
          onBack: () {},
        ),
      ),
    );
    expect(find.text('TA'), findsOneWidget);
    expect(find.text('她'), findsNothing);
  });

  test('喜好与礼物筛选取交集，重置后恢复', () {
    final likes = PreferenceItem(
      id: '1',
      name: '草莓',
      type: core.PreferenceType.LIKE,
      updatedAt: 1,
    );
    final dislikes = PreferenceItem(
      id: '2',
      name: '香菜',
      type: core.PreferenceType.DISLIKE,
      updatedAt: 2,
    );
    final filter = PreferenceFilter()..types.add(core.PreferenceType.LIKE);
    expect(filter.apply([likes, dislikes]).map((item) => item.name), ['草莓']);
    filter.reset();
    expect(filter.apply([likes, dislikes]), hasLength(2));

    final idea = GiftItem(
      id: 'g1',
      name: '围巾',
      status: core.GiftStatus.IDEA,
      updatedAt: 1,
    );
    final given = GiftItem(
      id: 'g2',
      name: '书',
      status: core.GiftStatus.GIVEN,
      updatedAt: 2,
    );
    final gifts = GiftFilter()..statuses.add(core.GiftStatus.IDEA);
    expect(gifts.apply([idea, given]).map((item) => item.name), ['围巾']);
    gifts.reset();
    expect(gifts.apply([idea, given]), hasLength(2));
  });

  testWidgets('筛选后无匹配给出重置，名称留空提示红色必填', (tester) async {
    final store = PreferenceStore(_UnusedClient());
    store.preferences.add(PreferenceItem(id: '1', name: '草莓', updatedAt: 1));
    store.markLoaded();
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(body: PreferencePage(store: store)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('草莓'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pref-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-like')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-done')));
    await tester.pumpAndSettle();
    expect(find.text('草莓'), findsOneWidget);

    store.preferences
      ..clear()
      ..add(
        PreferenceItem(
          id: '2',
          name: '香菜',
          type: core.PreferenceType.DISLIKE,
          updatedAt: 2,
        ),
      );
    store.notify();
    await tester.pump();
    expect(find.byKey(const ValueKey('filter-no-match')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-reset')));
    await tester.pumpAndSettle();
    expect(find.text('香菜'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pref-filter')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('filter-more')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const ValueKey('filter-more')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('filter-gift-added')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(
      find.byKey(const ValueKey('filter-sheet')),
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-gift-added')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-no-match')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-reset')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('pref-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('name-save')));
    await tester.pump();
    expect(find.text('请填写喜好名称'), findsOneWidget);
    expect(find.byKey(const ValueKey('pref-editor')), findsOneWidget);
  });

  testWidgets('设置页可见性入口展示当前状态', (tester) async {
    final visibility = ContentVisibility()..hidden = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: AppShell(
          days: const [],
          theme: core.Theme.PAPER_CALENDAR,
          visibility: visibility,
          settings: SettingsPage(
            theme: core.Theme.PAPER_CALENDAR,
            syncedDays: 0,
            onTheme: (_) {},
            visibility: visibility,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-visibility')),
      180,
    );
    expect(find.text('不可见'), findsOneWidget);
  });
}

class _GateHost extends StatefulWidget {
  const _GateHost({required this.gate});

  final PasswordGate gate;

  @override
  State<_GateHost> createState() => _GateHostState();
}

class _GateHostState extends State<_GateHost> {
  @override
  Widget build(BuildContext context) {
    if (!widget.gate.withinGrace) {
      return PasswordGatePage(
        gate: widget.gate,
        onUnlocked: () => setState(() {}),
      );
    }
    return AppShell(
      days: const [],
      theme: core.Theme.PAPER_CALENDAR,
      onLock: () => setState(widget.gate.lock),
    );
  }
}

/// 测试不访问网络。名称校验在保存之前返回，不会触发请求。
class _UnusedClient extends LingClient {
  _UnusedClient() : super(baseUrl: 'http://127.0.0.1:9', token: 'unused');
}
