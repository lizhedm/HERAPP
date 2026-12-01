import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('日卡片背景与封面按外框圆角裁剪', (tester) async {
    Future<void> checkCard(DayRecord record, core.CardState face) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lingThemeData(core.Theme.PAPER_CALENDAR),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 180,
                child: DayCard(
                  record: record,
                  face: face,
                  onToggle: () {},
                  onOpen: () {},
                ),
              ),
            ),
          ),
        ),
      );
      final visibleFace = tester
          .widget<DayCard>(find.byType(DayCard))
          .visibleFace;
      final card = tester.widget<Material>(
        find.byKey(ValueKey('day-card-${record.date}-${visibleFace.name}')),
      );
      expect(card.clipBehavior, Clip.antiAlias);
      expect(
        (card.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(paperCalendar.cardRadius * .72),
      );
    }

    await checkCard(
      const DayRecord(date: '2026-03-01', synced: true, messageCount: 1),
      core.CardState.COVER,
    );
    await checkCard(
      const DayRecord(date: '2026-03-02', synced: true, messageCount: 0),
      core.CardState.COVER,
    );
    await checkCard(
      const DayRecord(date: '2026-03-03', synced: true, messageCount: 1),
      core.CardState.SUMMARY,
    );
    await checkCard(
      const DayRecord(date: '2026-03-04', synced: false, messageCount: 0),
      core.CardState.COVER,
    );
  });
}
