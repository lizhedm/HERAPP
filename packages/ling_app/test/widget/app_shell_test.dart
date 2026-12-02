import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/design/design_page.dart';
import 'package:ling_app/design/design_surface.dart';
import 'package:ling_app/shell/app_shell.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  if (kIsWeb) {
    testWidgets('Web 五个主入口使用设计稿导航外壳', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lingThemeData(core.Theme.PAPER_CALENDAR),
          home: const AppShell(days: [], theme: core.Theme.PAPER_CALENDAR),
        ),
      );
      expect(find.byType(NavigationBar), findsNothing);
      final navigation = tester.widget<DesignNavigation>(
        find.byType(DesignNavigation),
      );
      expect(navigation.markup(rail: false), contains('class="navbar"'));
      expect(navigation.markup(rail: true), contains('class="rail-nav"'));
      navigation.select('4');
      await tester.pump();
      expect(
        tester.widget<DesignSurface>(find.byType(DesignSurface)).page.html,
        contains('class="syncstat"'),
      );
    });
    return;
  }

  testWidgets('底部五个入口可切换，时间墙保持年视图', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [], theme: core.Theme.PAPER_CALENDAR),
      ),
    );

    expect(find.byKey(const ValueKey('bottom-nav')), findsOneWidget);
    expect(find.text('还没有同步任何聊天记录'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-trend')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('trend-empty')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-preference')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('placeholder-喜好礼物')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-memory')));
    await tester.pumpAndSettle();
    expect(find.text('这段时间没有即将到来的纪念日'), findsOneWidget);
    await tester.tap(find.text('高光'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('memory-empty')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-page')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-wall')));
    await tester.pumpAndSettle();
    expect(find.text('还没有同步任何聊天记录'), findsOneWidget);
  });

  testWidgets('宽屏用左侧导航轨', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [], theme: core.Theme.PAPER_CALENDAR),
      ),
    );

    expect(find.byKey(const ValueKey('nav-rail')), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom-nav')), findsNothing);
  });

  testWidgets('主 Tab 切换保留已打开页面的状态', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(
          days: [],
          theme: core.Theme.PAPER_CALENDAR,
          trend: TextField(key: ValueKey('trend-persist')),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('nav-trend')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('trend-persist')), '保留状态');
    await tester.tap(find.byKey(const ValueKey('nav-wall')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-trend')));
    await tester.pump();
    expect(find.text('保留状态'), findsOneWidget);
  });

  testWidgets('主 Tab 切换只滑动底部指示器，页面不做位移动画', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const AppShell(days: [], theme: core.Theme.PAPER_CALENDAR),
      ),
    );
    expect(find.byType(AnimatedSlide), findsNothing);
    final start = tester
        .getTopLeft(find.byKey(const ValueKey('nav-indicator')))
        .dx;
    await tester.tap(find.byKey(const ValueKey('nav-trend')));
    await tester.pump();
    final indicator = tester.widget<AnimatedPositioned>(
      find.byKey(const ValueKey('nav-indicator')),
    );
    expect(indicator.duration, greaterThan(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 120));
    final middle = tester
        .getTopLeft(find.byKey(const ValueKey('nav-indicator')))
        .dx;
    await tester.pumpAndSettle();
    final end = tester
        .getTopLeft(find.byKey(const ValueKey('nav-indicator')))
        .dx;
    expect(middle, greaterThan(start));
    expect(middle, lessThan(end));
  });
}
