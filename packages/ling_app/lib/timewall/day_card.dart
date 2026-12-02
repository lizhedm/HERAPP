import 'dart:typed_data';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../theme/ling_theme.dart';
import 'marks.dart';
import '../memory/timeline_page.dart' show anniversaryColor;
import 'time_wall_data.dart';

/// 为 120 字总结保留完整排版空间的卡片宽高比。
const double kDayCardAspectRatio = 1 / 1.62;

/// 月视图里一张日卡片的可观察状态，供测试断言。
enum DayCardFace { cover, summary, unsynced, quiet, today }

/// 一张日卡片。
///
/// 点击区域分工（需求 4.4）：卡片主体在封面态与一句话总结态之间切换，
/// 右下角箭头进入日详情，两个区域互不干扰。未同步日与无消息日不参与两态切换。
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.record,
    required this.face,
    required this.onToggle,
    required this.onOpen,
    this.anniversaries = const [],
    this.allAnniversaries = const [],
    this.isToday = false,
    this.onLongPress,
    this.highlighted = false,
  });

  final DayRecord record;
  final List<core.Anniversary> anniversaries;
  final List<core.Anniversary> allAnniversaries;
  final bool isToday;

  /// 当前展示状态。封面与总结之外的取值由卡片按记录自行决定：
  /// 未同步与无消息日忽略传入的状态。
  final core.CardState face;

  final VoidCallback onToggle;
  final VoidCallback onOpen;
  final VoidCallback? onLongPress;

  /// 周定位态的描边高亮（需求 4.5）。
  final bool highlighted;

  DayCardFace get visibleFace {
    if (isToday) return DayCardFace.today;
    if (!record.synced) return DayCardFace.unsynced;
    if (record.isQuiet) return DayCardFace.quiet;
    return face == core.CardState.SUMMARY
        ? DayCardFace.summary
        : DayCardFace.cover;
  }

  bool get toggles =>
      visibleFace == DayCardFace.cover || visibleFace == DayCardFace.summary;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final face = visibleFace;
    final quiet = face == DayCardFace.quiet;
    return AspectRatio(
      aspectRatio: kDayCardAspectRatio,
      child: Opacity(
        opacity: quiet
            ? 0.4
            : face == DayCardFace.unsynced
            ? .7
            : 1,
        child: _card(context, palette, face),
      ),
    );
  }

  Widget _card(BuildContext context, LingPalette palette, DayCardFace face) {
    final radius = BorderRadius.circular(
      palette.cardRadius * (palette.isFrostedGlass ? 1.05 : .72),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: face == DayCardFace.quiet || face == DayCardFace.unsynced
            ? const []
            : palette.elevation,
      ),
      child: Material(
        key: ValueKey(
          record.weather(const core.WeatherService()) ==
                  core.WeatherType.RAINBOW
              ? 'day-card-${record.date}-rainbow'
              : 'day-card-${record.date}-${face.name}',
        ),
        color: face == DayCardFace.unsynced
            ? palette.surfaceContainerLow
            : palette.surface,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: _border(palette, face),
        ),
        shadowColor: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: InkWell(
                key: ValueKey('day-card-body-${record.date}'),
                borderRadius: BorderRadius.circular(palette.cardRadius),
                onTap: toggles ? onToggle : null,
                onLongPress: onLongPress,
                child: Stack(
                  children: [
                    Positioned.fill(child: _body(context, palette, face)),
                    if (face != DayCardFace.quiet)
                      Positioned(left: 7, bottom: 7, child: _marks(context)),
                    if (anniversaries.isNotEmpty)
                      Positioned(
                        left: 7,
                        right: 40,
                        bottom: 28,
                        child: _anniversaryTags(),
                      ),
                  ],
                ),
              ),
            ),
            // 箭头叠在卡片主体之上，点击只进入日详情，不切换卡片状态。
            Positioned(
              right: 0,
              bottom: 0,
              child: DetailArrow(
                tooltip: '进入 ${record.date} 日详情',
                onPressed: onOpen,
              ),
            ),
            if (face == DayCardFace.unsynced)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey('unsynced-outline'),
                    painter: _DashedCardOutline(
                      color: palette.outlineVariant,
                      radius: radius.topLeft.x,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  BorderSide _border(LingPalette palette, DayCardFace face) {
    if (highlighted) return BorderSide(color: palette.primary, width: 2.2);
    if (face == DayCardFace.today) {
      return BorderSide(color: palette.onSurface, width: 1.6);
    }
    if (face == DayCardFace.quiet) return BorderSide.none;
    if (face == DayCardFace.unsynced) return BorderSide.none;
    return BorderSide(color: palette.outline);
  }

  Widget _body(BuildContext context, LingPalette palette, DayCardFace face) {
    if ((face == DayCardFace.cover || face == DayCardFace.summary) &&
        record.weather(const core.WeatherService()) ==
            core.WeatherType.RAINBOW) {
      return _RainbowCardTransition(
        face: face,
        palette: palette,
        cover: _cover(context, palette, includeArt: false),
        summary: _summary(palette),
        veilColor: _emotionVeilColor(palette),
      );
    }
    return switch (face) {
      DayCardFace.unsynced => _unsynced(palette),
      DayCardFace.quiet => _quiet(palette),
      DayCardFace.summary => _summary(palette),
      DayCardFace.cover => _cover(context, palette),
      DayCardFace.today => _today(palette),
    };
  }

  Widget _today(LingPalette palette) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 9, 10, 40),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('${record.day}日', style: _number(palette, 15)),
            const SizedBox(width: 6),
            Container(
              key: const ValueKey('today-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: palette.primaryContainer,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '今天',
                style: TextStyle(
                  color: palette.onPrimaryContainer,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Spacer(),
            if (record.hasNote) const Icon(Icons.notes, size: 16),
          ],
        ),
        const SizedBox(height: 16),
        Text('今天正在进行中', style: _dim(palette, 12)),
      ],
    ),
  );

  Widget _anniversaryTags() {
    final visible = anniversaries.take(3).toList();
    return Row(
      key: const ValueKey('anniversary-tags'),
      children: [
        for (final item in visible)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 80),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                color: anniversaryColor(
                  item,
                  allAnniversaries,
                ).withValues(alpha: .18),
                child: Text(
                  switch (const core.AnniversaryService().milestoneOn(
                    item,
                    DateTime.parse(record.date),
                  )) {
                    final int days => '${item.name} · $days天',
                    null => item.name,
                  },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    color: anniversaryColor(item, allAnniversaries),
                  ),
                ),
              ),
            ),
          ),
        if (anniversaries.length > 3)
          Text(
            '+${anniversaries.length - 3}',
            style: const TextStyle(fontSize: 9),
          ),
      ],
    );
  }

  Widget _unsynced(LingPalette palette) {
    final summary = record.displaySummary;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('${record.day}', style: _number(palette, 32)),
          const SizedBox(height: 4),
          Text(
            '未同步',
            key: const ValueKey('unsynced-flag'),
            style: _dim(palette, 11),
          ),
          if (summary != null) ...[
            const SizedBox(height: 8),
            Text(
              summary,
              key: const ValueKey('unsynced-summary'),
              style: _dim(palette, 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _quiet(LingPalette palette) {
    return Container(
      key: const ValueKey('quiet-card'),
      color: palette.surfaceContainerLow,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: Text(
        '${record.day}',
        style: _number(palette, 32, color: palette.onSurfaceVariant),
      ),
    );
  }

  Widget _cover(
    BuildContext context,
    LingPalette palette, {
    bool includeArt = true,
  }) {
    final weather = record.weather(const core.WeatherService());
    final family = record.emotionType == null
        ? null
        : core.EmotionService.tintOf(
            record.emotionType!,
            record.emotionScore ?? 0,
            record.status,
          ).family;
    final veilColor = _emotionVeilColor(palette);
    final artInset = palette.theme == core.Theme.PAPER_CALENDAR ? 5.0 : 0.0;
    return Stack(
      key: const ValueKey('cover-face'),
      fit: StackFit.expand,
      children: [
        if (includeArt)
          Padding(
            padding: EdgeInsets.all(artInset),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(palette.cardRadius * .4),
              child: _coverArt(palette, family),
            ),
          ),
        if (includeArt && veilColor != null)
          Padding(
            padding: EdgeInsets.all(artInset),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(palette.cardRadius * .4),
              child: ColoredBox(
                key: const ValueKey('emotion-veil'),
                color: veilColor,
              ),
            ),
          ),
        Positioned(
          top: 7,
          left: 8,
          right: 8,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                key: const ValueKey('cover-date-chip'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.surface.withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('${record.day}', style: _number(palette, 13)),
              ),
              const Spacer(),
              Container(
                key: const ValueKey('cover-weather-chip'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                decoration: BoxDecoration(
                  color: palette.surface.withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WeatherIcon(
                      weather,
                      size: 14,
                      tooltip: record.weatherScore() == null
                          ? weatherLabel(weather)
                          : '${weatherLabel(weather)} · 天气综合分 ${record.weatherScore()}',
                    ),
                    if (family != null) ...[
                      const SizedBox(width: 4),
                      EmotionDot(family: family, size: 8),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color? _emotionVeilColor(LingPalette palette) {
    if (!core.EmotionService.isColored(record.status) ||
        record.emotionType == null) {
      return null;
    }
    final family = core.EmotionService.tintOf(
      record.emotionType!,
      record.emotionScore ?? 0,
      record.status,
    ).family;
    if (family == null) return null;
    return palette.emotionColor(family).withValues(alpha: palette.emotionVeil);
  }

  Widget _coverArt(LingPalette palette, core.EmotionColorFamily? family) {
    final bytes = record.coverBytes;
    if (bytes == null) {
      final base = record.evaluated
          ? palette.emotionColor(family)
          : palette.surfaceContainerLow;
      return Container(
        key: const ValueKey('cover-placeholder'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              base.withValues(alpha: .55),
              base,
              base.withValues(alpha: .78),
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              key: const ValueKey('cover-texture'),
              painter: _CoverTexturePainter(
                color: record.evaluated
                    ? Colors.white.withValues(alpha: palette.coverTexture * .1)
                    : palette.outlineVariant.withValues(alpha: .15),
              ),
            ),
            CustomPaint(
              key: const ValueKey('cover-placeholder-guide'),
              painter: _CoverGuidePainter(
                color: Colors.white.withValues(alpha: .26),
              ),
            ),
          ],
        ),
      );
    }
    return Image.memory(
      Uint8List.fromList(bytes),
      key: const ValueKey('cover-image'),
      fit: BoxFit.cover,
      gaplessPlayback: true,
    );
  }

  Widget _summary(LingPalette palette) {
    final weather = record.weather(const core.WeatherService());
    final family = record.emotionType == null
        ? null
        : core.EmotionService.tintOf(
            record.emotionType!,
            record.emotionScore ?? 0,
            record.status,
          ).family;
    final summary = record.displaySummary;
    final empty = summary == null;
    final failed = record.status == core.EvaluationStatus.FAILED;
    final text = record.hidden
        ? '内容已隐藏'
        : empty
        ? (failed ? '总结生成失败' : '今天还没有总结')
        : summary;
    return Padding(
      key: const ValueKey('summary-face'),
      padding: EdgeInsets.fromLTRB(9, 4, 9, anniversaries.isEmpty ? 44 : 46),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('${record.day}', style: _number(palette, 15)),
              const SizedBox(width: 6),
              WeatherIcon(weather, size: 14),
              const SizedBox(width: 4),
              if (family != null) EmotionDot(family: family, size: 9),
              const Spacer(),
              if (record.evaluated && !record.hidden && !empty)
                Container(
                  key: const ValueKey('summary-source'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: record.summaryEdited
                        ? palette.primaryContainer
                        : palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    record.summaryEdited ? '已编辑' : 'AI',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: record.summaryEdited
                          ? palette.onPrimaryContainer
                          : palette.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 0),
          Expanded(
            child: Text(
              text,
              key: ValueKey(
                empty || record.hidden ? 'summary-empty' : 'summary-text',
              ),
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: empty || record.hidden
                    ? palette.onSurfaceVariant
                    : palette.onSurface,
              ),
            ),
          ),
          if (empty && !record.hidden)
            Text(
              failed ? '可重试' : '评估完成后自动生成',
              key: const ValueKey('summary-hint'),
              style: _dim(palette, 10.5),
            ),
        ],
      ),
    );
  }

  Widget _marks(BuildContext context) {
    final marks = <MarkKind>[
      if (record.highlight) MarkKind.highlight,
      if (record.favorite) MarkKind.favorite,
      if (record.hasNote) MarkKind.note,
      if (record.status == core.EvaluationStatus.STALE) MarkKind.stale,
    ];
    if (marks.isEmpty) return const SizedBox.shrink();
    return Row(
      key: const ValueKey('mark-row'),
      mainAxisSize: MainAxisSize.min,
      children: [for (final mark in marks) MarkBadge(mark)],
    );
  }

  TextStyle _number(LingPalette palette, double size, {Color? color}) =>
      TextStyle(
        fontFamily: palette.numberFont,
        fontWeight: palette.numberWeight,
        fontSize: size,
        color: color ?? palette.onSurface,
      );

  TextStyle _dim(LingPalette palette, double size) =>
      TextStyle(fontSize: size, color: palette.onSurfaceVariant);
}

enum _RainbowPhase { cover, forward, summary, reverse }

class _RainbowCardTransition extends StatefulWidget {
  const _RainbowCardTransition({
    required this.face,
    required this.palette,
    required this.cover,
    required this.summary,
    required this.veilColor,
  });

  final DayCardFace face;
  final LingPalette palette;
  final Widget cover;
  final Widget summary;
  final Color? veilColor;

  @override
  State<_RainbowCardTransition> createState() => _RainbowCardTransitionState();
}

class _RainbowCardTransitionState extends State<_RainbowCardTransition> {
  VideoPlayerController? _controller;
  VideoPlayerController? _pending;
  String? _displayAsset;
  late _RainbowPhase _phase;
  bool _ready = false;
  double _textOpacity = 0;
  Duration _fadeDuration = const Duration(seconds: 2);
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _phase = widget.face == DayCardFace.summary
        ? _RainbowPhase.summary
        : _RainbowPhase.cover;
    _textOpacity = _phase == _RainbowPhase.summary ? 1 : 0;
    _prepare(
      _phase == _RainbowPhase.summary
          ? 'assets/weather/rainbow-reverse.mp4'
          : 'assets/weather/rainbow.mp4',
      _generation,
      play: false,
    );
  }

  @override
  void didUpdateWidget(covariant _RainbowCardTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.face == widget.face) return;
    _start(
      widget.face == DayCardFace.summary
          ? _RainbowPhase.forward
          : _RainbowPhase.reverse,
    );
  }

  void _start(_RainbowPhase phase) {
    final generation = ++_generation;
    _pending?.dispose();
    _pending = null;
    _controller?.removeListener(_onVideoChanged);
    _phase = phase;
    _textOpacity = phase == _RainbowPhase.forward ? 0 : 1;
    _fadeDuration = phase == _RainbowPhase.forward
        ? const Duration(seconds: 2)
        : const Duration(milliseconds: 500);
    final asset = phase == _RainbowPhase.forward
        ? 'assets/weather/rainbow.mp4'
        : 'assets/weather/rainbow-reverse.mp4';
    if (_ready && _displayAsset == asset && _controller != null) {
      _play(_controller!, generation);
    } else {
      _prepare(asset, generation, play: true);
    }
  }

  Future<void> _prepare(
    String asset,
    int generation, {
    required bool play,
  }) async {
    final controller = VideoPlayerController.asset(asset);
    _pending = controller;
    try {
      await controller.initialize();
      if (!mounted || generation != _generation) return;
      await controller.setVolume(0);
      if (!mounted || generation != _generation) return;
      await controller.seekTo(Duration.zero);
      if (!mounted || generation != _generation) return;
      final previous = _controller;
      _controller = controller;
      _pending = null;
      _displayAsset = asset;
      setState(() => _ready = true);
      previous?.dispose();
      if (play) _play(controller, generation, seek: false);
    } catch (error) {
      debugPrint('Rainbow video preparation failed: $error');
      if (mounted && generation == _generation && play) _finish();
    }
  }

  Future<void> _play(
    VideoPlayerController controller,
    int generation, {
    bool seek = true,
  }) async {
    try {
      if (seek) await controller.seekTo(Duration.zero);
      if (!mounted || generation != _generation) return;
      controller.addListener(_onVideoChanged);
      await controller.play();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation) {
          setState(
            () => _textOpacity = _phase == _RainbowPhase.forward ? 1 : 0,
          );
        }
      });
    } catch (error) {
      debugPrint('Rainbow video playback failed: $error');
      if (mounted && generation == _generation) _finish();
    }
  }

  void _onVideoChanged() {
    final value = _controller?.value;
    if (mounted &&
        (_phase == _RainbowPhase.forward || _phase == _RainbowPhase.reverse) &&
        value != null &&
        (value.isCompleted || value.hasError)) {
      _finish();
    }
  }

  void _finish() {
    ++_generation;
    _controller?.removeListener(_onVideoChanged);
    setState(() {
      _phase = _phase == _RainbowPhase.forward
          ? _RainbowPhase.summary
          : _RainbowPhase.cover;
      _textOpacity = _phase == _RainbowPhase.summary ? 1 : 0;
    });
  }

  @override
  void dispose() {
    _controller?.removeListener(_onVideoChanged);
    _controller?.dispose();
    _pending?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = widget.palette.theme == core.Theme.PAPER_CALENDAR ? 5.0 : 0.0;
    return Stack(
      key: switch (_phase) {
        _RainbowPhase.cover => const ValueKey('cover-face'),
        _RainbowPhase.summary => const ValueKey('rainbow-summary-scene'),
        _ => const ValueKey('rainbow-animation'),
      },
      fit: StackFit.expand,
      children: [
        Padding(
          padding: EdgeInsets.all(inset),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.palette.cardRadius * .4),
            child: _ready && _controller != null
                ? ClipRect(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _controller!.value.size.width,
                        height: _controller!.value.size.height,
                        child: VideoPlayer(_controller!),
                      ),
                    ),
                  )
                : const ColoredBox(color: Colors.black),
          ),
        ),
        if (widget.veilColor != null)
          Padding(
            padding: EdgeInsets.all(inset),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                widget.palette.cardRadius * .4,
              ),
              child: ColoredBox(
                key: _phase == _RainbowPhase.cover
                    ? const ValueKey('emotion-veil')
                    : const ValueKey('rainbow-animation-veil'),
                color: widget.veilColor!,
              ),
            ),
          ),
        if (_phase == _RainbowPhase.cover)
          Positioned.fill(child: IgnorePointer(child: widget.cover)),
        if (_phase != _RainbowPhase.cover)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                key: const ValueKey('rainbow-summary-opacity'),
                opacity: _textOpacity,
                duration: _fadeDuration,
                child: ColoredBox(
                  color: widget.palette.surface.withValues(alpha: .82 * .7),
                  child: widget.summary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DashedCardOutline extends CustomPainter {
  const _DashedCardOutline({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(1, 1, size.width - 2, size.height - 2),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 7) {
        final end = start + 4 < metric.length ? start + 4 : metric.length;
        canvas.drawPath(metric.extractPath(start, end), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCardOutline oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _CoverTexturePainter extends CustomPainter {
  const _CoverTexturePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < size.width; x += 22) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoverTexturePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _CoverGuidePainter extends CustomPainter {
  const _CoverGuidePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 1;
    canvas.drawLine(Offset.zero, Offset(size.width, size.height), line);
    canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), line);
    const inset = 5.0;
    const tick = 9.0;
    for (final x in [inset, size.width - inset]) {
      for (final y in [inset, size.height - inset]) {
        final dx = x == inset ? tick : -tick;
        final dy = y == inset ? tick : -tick;
        canvas.drawLine(Offset(x, y), Offset(x + dx, y), line);
        canvas.drawLine(Offset(x, y), Offset(x, y + dy), line);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CoverGuidePainter oldDelegate) =>
      oldDelegate.color != color;
}
