import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/timeline_page.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  const item = core.Anniversary(
    id: 'a',
    name: '相识',
    targetDate: '2026-01-01',
    milestoneDays: [100],
  );

  testWidgets('时间线为固定天数发生日标明节点', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelinePage(
            days: const [],
            anniversaries: const [item],
            today: DateTime(2026, 4, 1),
            contentHidden: false,
          ),
        ),
      ),
    );
    expect(find.text('2026-04-11'), findsOneWidget);
    expect(find.text('相识 · 100天'), findsOneWidget);
  });

  testWidgets('时间墙彩色标签标明固定天数节点', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 180,
              child: DayCard(
                record: DayRecord(
                  date: '2026-04-11',
                  synced: true,
                  messageCount: 1,
                ),
                face: core.CardState.COVER,
                anniversaries: [item],
                allAnniversaries: [item],
                onToggle: _noop,
                onOpen: _noop,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('相识 · 100天'), findsOneWidget);
  });
}

void _noop() {}
