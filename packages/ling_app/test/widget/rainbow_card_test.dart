import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/theme/ling_theme.dart';
import 'package:ling_app/timewall/day_card.dart';
import 'package:ling_app/timewall/month_view.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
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
    core.CardState face,
  ) => tester.pumpWidget(
    MaterialApp(
      theme: lingThemeData(core.Theme.PAPER_CALENDAR),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 174,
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

  Future<void> showInteractiveCard(
    WidgetTester tester, {
    core.CardState initialFace = core.CardState.COVER,
  }) {
    var face = initialFace;
    return tester.pumpWidget(
      MaterialApp(
        theme: lingThemeData(core.Theme.PAPER_CALENDAR),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 174,
              child: StatefulBuilder(
                builder: (context, setState) => DayCard(
                  record: rainbow,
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
  }

  testWidgets('彩虹封面直接显示视频首帧，其他天气保留原封面', (tester) async {
    final previous = VideoPlayerPlatform.instance;
    final player = _TestVideoPlayerPlatform();
    VideoPlayerPlatform.instance = player;
    addTearDown(() => VideoPlayerPlatform.instance = previous);
    await showCard(tester, rainbow, core.CardState.COVER);
    await tester.pump();
    await tester.pump();
    expect(player.assets, ['assets/weather/rainbow.mp4']);
    expect(player.playCount, 0);
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsNothing);

    await showCard(
      tester,
      const DayRecord(date: '2026-03-04', synced: true, messageCount: 12),
      core.CardState.COVER,
    );
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsNothing);
    expect(find.byKey(const ValueKey('cover-placeholder')), findsOneWidget);
  });

  testWidgets('彩虹卡片正放时文字覆盖动画并渐显', (tester) async {
    final previous = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _TestVideoPlayerPlatform();
    addTearDown(() => VideoPlayerPlatform.instance = previous);
    await showInteractiveCard(tester);
    expect(find.byKey(const ValueKey('emotion-veil')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey('rainbow-animation')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('rainbow-animation-veil')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);
    final fade = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('rainbow-summary-opacity')),
    );
    expect(fade.opacity, 1);
    expect(fade.duration, const Duration(seconds: 2));
    final background = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byKey(const ValueKey('rainbow-summary-opacity')),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(background.color.a, closeTo(.82 * .7, .001));
  });

  testWidgets('正放停在末帧，反放时文字淡出并停在首帧', (tester) async {
    final previous = VideoPlayerPlatform.instance;
    final player = _TestVideoPlayerPlatform();
    VideoPlayerPlatform.instance = player;
    addTearDown(() => VideoPlayerPlatform.instance = previous);

    await showInteractiveCard(tester);
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(player.assets, ['assets/weather/rainbow.mp4']);
    expect(player.playCount, 1);
    expect(find.byKey(const ValueKey('rainbow-animation')), findsOneWidget);
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);

    player.complete(1);
    await tester.pump();
    await tester.pump();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(player.disposeCount, 0);
    expect(find.byKey(const ValueKey('rainbow-last-frame')), findsNothing);
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(player.assets, [
      'assets/weather/rainbow.mp4',
      'assets/weather/rainbow-reverse.mp4',
    ]);
    expect(player.playCount, 2);
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.byKey(const ValueKey('rainbow-summary-opacity')),
          )
          .opacity,
      0,
    );
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.byKey(const ValueKey('rainbow-summary-opacity')),
          )
          .duration,
      const Duration(milliseconds: 500),
    );
    player.complete(2);
    await tester.pump();
    await tester.pump();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsNothing);
    expect(find.byKey(const ValueKey('summary-text')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.pump();
    expect(player.assets.last, 'assets/weather/rainbow.mp4');
    expect(player.playCount, 3);
  });

  testWidgets('默认总结态不自动播放，切换到总结才播放', (tester) async {
    final previous = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = _TestVideoPlayerPlatform();
    addTearDown(() => VideoPlayerPlatform.instance = previous);
    final states = MonthCardStates(core.CardState.SUMMARY);
    await showCard(tester, rainbow, states.of(rainbow.date));
    expect(find.byKey(const ValueKey('summary-text')), findsOneWidget);
    await tester.pump();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(find.byKey(const ValueKey('rainbow-animation')), findsNothing);

    states.toggle(rainbow.date);
    expect(states.of(rainbow.date), core.CardState.COVER);
    states.toggle(rainbow.date);
    expect(states.of(rainbow.date), core.CardState.SUMMARY);
  });

  testWidgets('默认总结态首次点击从末帧倒放到封面', (tester) async {
    final previous = VideoPlayerPlatform.instance;
    final player = _TestVideoPlayerPlatform();
    VideoPlayerPlatform.instance = player;
    addTearDown(() => VideoPlayerPlatform.instance = previous);

    await showInteractiveCard(tester, initialFace: core.CardState.SUMMARY);
    await tester.pump();
    await tester.pump();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(player.assets, ['assets/weather/rainbow-reverse.mp4']);
    expect(player.playCount, 0);

    await tester.tap(find.byKey(const ValueKey('day-card-body-2026-03-03')));
    await tester.pump();
    await tester.pump();
    expect(player.assets.single, 'assets/weather/rainbow-reverse.mp4');
    player.complete(1);
    await tester.pump();
    await tester.pump();
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(find.byKey(const ValueKey('rainbow-cover-image')), findsNothing);
  });
}

class _TestVideoPlayerPlatform extends VideoPlayerPlatform {
  final events = <int, StreamController<VideoEvent>>{};
  final assets = <String>[];
  int playCount = 0;
  int disposeCount = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int> create(DataSource source) async {
    assets.add(source.asset!);
    final id = assets.length;
    events[id] = StreamController<VideoEvent>();
    events[id]!.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        size: const Size(1080, 1080),
        duration: const Duration(seconds: 5),
      ),
    );
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => events[playerId]!.stream;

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
    await events[playerId]!.close();
  }

  void complete(int playerId) =>
      events[playerId]!.add(VideoEvent(eventType: VideoEventType.completed));
}
