import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('彩虹卡片在 Android 上播放动画后显示总结', (tester) async {
    const record = DayRecord(
      date: '2026-03-03',
      synced: true,
      messageCount: 12,
      status: core.EvaluationStatus.SUCCESS,
      overallScore: 98,
      intimacyScore: 98,
      emotionScore: 98,
      balance: 98,
      aiSummary: '今天很开心',
    );
    var face = core.CardState.COVER;
    await tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: StatefulBuilder(
                builder: (context, setState) => DayCard(
                  record: record,
                  face: face,
                  animateRainbowSummary: face == core.CardState.SUMMARY,
                  onToggle: () => setState(() => face = core.CardState.SUMMARY),
                  onOpen: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    final video = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    expect(video.controller.value.isInitialized, isTrue);
    expect(video.controller.value.isPlaying, isTrue);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 7));
    });
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);
  });
}
