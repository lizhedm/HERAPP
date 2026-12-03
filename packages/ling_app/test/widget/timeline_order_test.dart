import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/timeline_page.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('同一天的纪念日显示在小本本上方', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelinePage(
            today: DateTime(2026, 12, 1),
            contentHidden: false,
            days: const [
              DayRecord(
                date: '2026-12-05',
                synced: true,
                messageCount: 1,
                note: '共同旅行',
              ),
            ],
            anniversaries: const [
              core.Anniversary(
                id: 'trip',
                name: '旅行纪念日',
                targetDate: '2026-12-05',
              ),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('旅行纪念日')).dy,
      lessThan(tester.getTopLeft(find.text('共同旅行')).dy),
    );
  });
}
