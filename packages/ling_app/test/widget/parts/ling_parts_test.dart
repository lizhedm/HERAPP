import 'package:flutter_test/flutter_test.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/widgets/parts/ling_parts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('form and documentation parts preserve their public contracts', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.COLOR_FIELD),
        home: Scaffold(
          body: ListView(
            children: [
              LingTextInput(initialValue: '初始值'),
              LingPeriodNav(label: '2026 年 11 月', subtitle: '均分 80'),
              LingDocSections(
                sections: const [LingDocSection(title: '说明', paragraphs: ['正文'])],
              ),
              LingSegmented<int>(
                values: const [0, 1],
                selected: selected,
                labels: const ['一', '二'],
                onChanged: (value) => selected = value,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('初始值'), findsOneWidget);
    expect(find.text('说明'), findsOneWidget);
    await tester.tap(find.text('二'));
    expect(selected, 1);
  });

  test('theme kind aliases the core theme values', () {
    expect(LingThemeKind.values, hasLength(4));
    expect(LingThemeKind.fromCore(core.Theme.STAR_MAP), LingThemeKind.STAR_MAP);
    expect(LingThemeKind.STAR_MAP.coreTheme, core.Theme.STAR_MAP);
  });

  testWidgets('sync state view exposes stage progress and failure actions', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.STAR_MAP),
        home: LingSyncStateView(
          status: core.SyncStatus.SYNCING,
          completed: 2,
          total: 5,
          phase: '拉取日文件',
        ),
      ),
    );
    expect(find.text('拉取日文件'), findsOneWidget);
    expect(find.text('2 / 5'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.STAR_MAP),
        home: LingSyncStateView(
          status: core.SyncStatus.AUTH_FAILED,
          onRetry: () {},
          onOffline: () {},
        ),
      ),
    );
    expect(find.text('鉴权失败'), findsOneWidget);
    expect(find.text('离线查看'), findsOneWidget);
  });

  testWidgets('parts expose the responsive application chrome', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: const LingResponsiveFrame(
          child: Column(
            children: [
              LingStatusBar(),
              LingAppBar(title: '时间墙'),
              Expanded(child: LingEmptyState(title: '还没有聊天记录')),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(LingStatusBar), findsOneWidget);
    expect(find.byType(LingAppBar), findsOneWidget);
    expect(find.text('还没有聊天记录'), findsOneWidget);
    expect(find.byKey(const ValueKey('responsive-frame')), findsOneWidget);
  });

  testWidgets('glass panels use a backdrop filter and theme tokens', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.FROSTED_GLASS),
        home: const LingGlassPanel(child: Text('材质')),
      ),
    );

    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.text('材质'), findsOneWidget);
  });
}
