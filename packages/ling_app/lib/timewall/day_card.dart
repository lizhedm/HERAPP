import 'dart:typed_data';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import 'marks.dart';
import '../memory/timeline_page.dart' show anniversaryColor;
import 'time_wall_data.dart';

/// 卡片宽高比 3:4（需求 4.6）。
const double kDayCardAspectRatio = 3 / 4;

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
        opacity: quiet ? 0.4 : 1,
        child: _card(context, palette, face),
      ),
    );
  }

  Widget _card(BuildContext context, LingPalette palette, DayCardFace face) {
    final radius = BorderRadius.circular(palette.cardRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: face == DayCardFace.quiet || face == DayCardFace.unsynced
            ? const []
            : palette.elevation,
      ),
      child: Material(
        key: ValueKey('day-card-${record.date}-${face.name}'),
        color: palette.surface,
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
                      Positioned(top: 8, right: 8, child: _marks(context)),
                    if (anniversaries.isNotEmpty)
                      Positioned(
                        left: 5,
                        right: 37,
                        bottom: 5,
                        child: _anniversaryTags(),
                      ),
                  ],
                ),
              ),
            ),
            // 箭头叠在卡片主体之上，点击只进入日详情，不切换卡片状态。
            Positioned(
              right: 4,
              bottom: 4,
              child: DetailArrow(
                tooltip: '进入 ${record.date} 日详情',
                onPressed: onOpen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  BorderSide _border(LingPalette palette, DayCardFace face) {
    if (highlighted) return BorderSide(color: palette.primary, width: 2.2);
    if (face == DayCardFace.quiet) return BorderSide.none;
    if (face == DayCardFace.unsynced) {
      return BorderSide(
        color: palette.outlineVariant,
        style: BorderStyle.solid,
      );
    }
    return BorderSide(color: palette.outline);
  }

  Widget _body(BuildContext context, LingPalette palette, DayCardFace face) {
    return switch (face) {
      DayCardFace.unsynced => _unsynced(palette),
      DayCardFace.quiet => _quiet(palette),
      DayCardFace.summary => _summary(palette),
      DayCardFace.cover => _cover(context, palette),
      DayCardFace.today => _today(palette),
    };
  }

  Widget _today(LingPalette palette) => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${record.day}', style: _number(palette, 23)),
        const SizedBox(height: 5),
        Text(
          '今天',
          style: TextStyle(color: palette.primary, fontWeight: FontWeight.w700),
        ),
        const Spacer(),
        Text('进行中', style: _dim(palette, 12)),
        if (record.hasNote) const Icon(Icons.notes, size: 16),
      ],
    ),
  );

  Widget _anniversaryTags() {
    final visible = anniversaries.take(3).toList();
    return Wrap(
      spacing: 3,
      runSpacing: 3,
      children: [
        for (final item in visible)
          Container(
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
        crossAxisAlignment: CrossAxisAlignment.start,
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

  Widget _cover(BuildContext context, LingPalette palette) {
    final weather = record.weather(const core.WeatherService());
    final score = record.weatherScore();
    final family = record.emotionType == null
        ? null
        : core.EmotionService.tintOf(
            record.emotionType!,
            record.emotionScore ?? 0,
            record.status,
          ).family;
    final showVeil =
        core.EmotionService.isColored(record.status) && family != null;
    return Stack(
      key: const ValueKey('cover-face'),
      fit: StackFit.expand,
      children: [
        _coverArt(palette),
        if (showVeil)
          ColoredBox(
            key: const ValueKey('emotion-veil'),
            color: palette
                .emotionColor(family)
                .withValues(alpha: palette.emotionVeil),
          ),
        Positioned(
          top: 8,
          right: 44,
          child: family == null
              ? const SizedBox.shrink()
              : EmotionDot(family: family),
        ),
        Positioned(
          left: 8,
          right: 44,
          bottom: anniversaries.isEmpty ? 8 : 42,
          child: Container(
            key: const ValueKey('cover-info-bar'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: palette.scrim,
              borderRadius: BorderRadius.circular(
                palette.chipRadius.clamp(0, 8),
              ),
            ),
            child: Row(
              children: [
                Text(
                  '${record.day}',
                  style: _number(palette, 16, color: Colors.white),
                ),
                const SizedBox(width: 6),
                WeatherIcon(weather, size: 15),
                const SizedBox(width: 4),
                Text(
                  scoreText(score),
                  key: const ValueKey('weather-score'),
                  style: _number(palette, 13, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _coverArt(LingPalette palette) {
    final bytes = record.coverBytes;
    if (bytes == null) {
      return Container(
        key: const ValueKey('cover-placeholder'),
        color: palette.surfaceContainerLow,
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
      padding: EdgeInsets.fromLTRB(10, 10, 10, anniversaries.isEmpty ? 40 : 62),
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
            ],
          ),
          const SizedBox(height: 8),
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
