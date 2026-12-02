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

  testWidgets('彩虹卡片在 Android 上正放、停末帧并反放回首帧', (tester) async {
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
                  onToggle: () => setState(() {
                    face = face == core.CardState.COVER
                        ? core.CardState.SUMMARY
                        : core.CardState.COVER;
                  }),
                  onOpen: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    final cover = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    expect(cover.controller.value.isInitialized, isTrue);
    expect(cover.controller.value.isPlaying, isFalse);
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    final video = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    expect(video.controller.value.isInitialized, isTrue);
    expect(video.controller.value.isPlaying, isTrue);
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 7));
    });
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);
    final lastFrame = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    expect(lastFrame.controller, same(video.controller));
    expect(lastFrame.controller.value.isPlaying, isFalse);
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    final reverse = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    expect(reverse.controller.value.isInitialized, isTrue);
    expect(reverse.controller.value.isPlaying, isTrue);

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 7));
    });
    await tester.pump();
    await tester.pump();
    final firstFrame = tester.widget<VideoPlayer>(find.byType(VideoPlayer));
    expect(firstFrame.controller.value.isPlaying, isFalse);
    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const ValueKey('summary-text')), findsNothing);
  });
}
