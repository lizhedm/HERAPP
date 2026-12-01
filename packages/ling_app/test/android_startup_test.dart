import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/gate/password_gate.dart';
import 'package:ling_app/main.dart';
import 'package:ling_app/shell/app_shell.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/time_wall.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Android 底栏使用设计稿的 65 dp 高度', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [], theme: core.Theme.PAPER_CALENDAR),
      ),
    );

    expect(tester.getSize(find.byKey(const ValueKey('bottom-nav'))).height, 65);
  });

  testWidgets('从 Android 月视图按系统返回回到月份选择页', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const TimeWall(
          theme: core.Theme.PAPER_CALENDAR,
          days: [DayRecord(date: '2026-01-25', synced: true, messageCount: 4)],
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('year-card-2026')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-cell-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timewall-month')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timewall-monthPicker')), findsOneWidget);
  });

  testWidgets('Android 门禁使用 A2 品牌标记和遮蔽输入', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: PasswordGatePage(gate: PasswordGate(), onUnlocked: () {}),
      ),
    );

    expect(find.text('LL'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('gate-password')))
          .obscureText,
      isTrue,
    );
    final button = find.byKey(const ValueKey('gate-submit'));
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });

  testWidgets('缺少后端配置时进入待配置页', (tester) async {
    await tester.pumpWidget(const LingApp(baseUrl: '', token: ''));

    expect(
      find.byKey(const ValueKey('sync-state-PENDING_CONFIG')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('password-gate')), findsNothing);

    expect(find.textContaining('应用配置文件'), findsNothing);
    await tester.tap(find.text('配置后端'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('connection-url')), findsOneWidget);
    expect(find.byKey(const ValueKey('connection-token')), findsOneWidget);
  });

  testWidgets('无效地址和空白令牌均不进入门禁', (tester) async {
    for (final (url, token) in [
      ('/v1', 'fixture-token'),
      ('https://example.test', '  '),
      ('https://user@example.test', 'fixture-token'),
    ]) {
      await tester.pumpWidget(LingApp(baseUrl: url, token: token));
      expect(
        find.byKey(const ValueKey('sync-state-PENDING_CONFIG')),
        findsOneWidget,
      );
    }
  });
}
