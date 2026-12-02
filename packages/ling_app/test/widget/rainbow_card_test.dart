import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/month_view.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  const rainbow = DayRecord(
    date: '2026-03-03',
    synced: true,
    messageCount: 12,
    status: core.EvaluationStatus.SUCCESS,
    overallScore: 98,
    intimacyScore: 98,
    emotionScore: 98,
    balance: 98,
    emotionType: core.EmotionType.HAPPY,
    aiSummary: '今天很开心',
  );

  Future<void> showCard(
    WidgetTester tester,
    DayRecord record,
    core.CardState face, {
    bool animateRainbowSummary = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: lingThemeData(core.Theme.PAPER_CALENDAR),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 174,
            child: DayCard(
              record: record,
              face: face,
              animateRainbowSummary: animateRainbowSummary,
              onToggle: () {},
              onOpen: () {},
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('彩虹封面使用指定图片，其他天气保留原封面', (tester) async {
    await showCard(tester, rainbow, core.CardState.COVER);
    final image = tester.widget<Image>(
      find.byKey(const ValueKey('rainbow-cover-image')),
    );
    expect((image.image as AssetImage).assetName, 'assets/weather/rainbow.png');
    expect(image.fit, BoxFit.cover);

    await showCard(
      tester,
      const DayRecord(date: '2026-03-04', synced: true, messageCount: 12),
      core.CardState.COVER,
    );
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsNothing);
    expect(find.byKey(const ValueKey('cover-placeholder')), findsOneWidget);
  });

  testWidgets('彩虹卡片切到总结时先展示动画画面', (tester) async {
    await showCard(tester, rainbow, core.CardState.COVER);
    expect(find.byKey(const ValueKey('emotion-veil')), findsOneWidget);
    await showCard(
      tester,
      rainbow,
      core.CardState.SUMMARY,
      animateRainbowSummary: true,
    );

    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsNothing);
    expect(find.byKey(const ValueKey('rainbow-animation')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('rainbow-animation-veil')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('summary-text')), findsNothing);
  });

  testWidgets('彩虹动画播放一次后显示总结，返回封面释放播放器', (tester) async {
    final previous = VideoPlayerPlatform.instance;
    final player = _TestVideoPlayerPlatform();
    VideoPlayerPlatform.instance = player;
    addTearDown(() => VideoPlayerPlatform.instance = previous);

    await showCard(
      tester,
      rainbow,
      core.CardState.SUMMARY,
      animateRainbowSummary: true,
    );
    await tester.pump();
    expect(player.asset, 'assets/weather/rainbow.mp4');
    expect(player.playCount, 1);
    expect(find.byKey(const ValueKey('rainbow-animation')), findsOneWidget);

    player.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('rainbow-animation')), findsNothing);
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);

    await showCard(tester, rainbow, core.CardState.COVER);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(player.disposeCount, 1);
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsOneWidget);
  });

  testWidgets('默认总结态不自动播放，切换到总结才播放', (tester) async {
    final states = MonthCardStates(core.CardState.SUMMARY);
    await showCard(tester, rainbow, states.of(rainbow.date));
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);
    expect(find.byKey(const ValueKey('rainbow-animation')), findsNothing);

    states.toggle(rainbow.date);
    expect(states.isToggledToSummary(rainbow.date), isFalse);
    states.toggle(rainbow.date);
    expect(states.isToggledToSummary(rainbow.date), isTrue);
  });
}

class _TestVideoPlayerPlatform extends VideoPlayerPlatform {
  final events = StreamController<VideoEvent>();
  String? asset;
  int playCount = 0;
  int disposeCount = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int> create(DataSource source) async {
    asset = source.asset;
    events.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        size: const Size(1080, 1080),
        duration: const Duration(seconds: 5),
      ),
    );
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => events.stream;

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<void> play(int playerId) async => playCount++;

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildView(int playerId) => const ColoredBox(color: Colors.black);

  @override
  Future<void> dispose(int playerId) async {
    disposeCount++;
    await events.close();
  }

  void complete() =>
      events.add(VideoEvent(eventType: VideoEventType.completed));
}
