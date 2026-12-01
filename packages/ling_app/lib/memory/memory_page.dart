import 'dart:typed_data';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_components.dart';
import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../theme/ling_theme.dart';
import '../timewall/marks.dart';
import '../timewall/time_wall_data.dart';
import '../widgets/parts/ling_parts.dart';
import 'timeline_page.dart';

/// 一条高光。自动生成的按需求 8.1 判定类型，手动标记固定为综合高光。
class HighlightEntry {
  const HighlightEntry({
    required this.day,
    required this.type,
    this.deleted = false,
  });

  final DayRecord day;
  final core.HighlightType type;
  final bool deleted;
}

/// 从已评估日期里挑出达到阈值的高光，按日期倒序。
List<HighlightEntry> autoHighlights(List<DayRecord> days) {
  const service = core.HighlightService();
  final entries = <HighlightEntry>[];
  for (final day in days) {
    if (day.autoHighlight && !day.highlight) continue;
    final type = day.highlight && !day.autoHighlight
        ? core.HighlightType.OVERALL
        : day.countsInAggregate
        ? service.typeOf(
            day.overallScore ?? 0,
            day.emotionScore ?? 0,
            day.intimacyScore ?? 0,
            day.funMoments.length,
          )
        : null;
    if (type != null) entries.add(HighlightEntry(day: day, type: type));
  }
  entries.sort((a, b) => b.day.date.compareTo(a.day.date));
  return entries;
}

const highlightTypeLabels = {
  core.HighlightType.OVERALL: '综合高光',
  core.HighlightType.HIGH_INTIMACY: '高亲密',
  core.HighlightType.HIGH_EMOTION: '高情绪',
  core.HighlightType.FUN: '有趣对话',
  core.HighlightType.HIGH_SCORE: '高总分',
};

/// 回忆页。顶部按高光类型筛选，点击条目交给调用方打开日详情（需求 8）。
class MemoryPage extends StatefulWidget {
  const MemoryPage({
    super.key,
    required this.days,
    this.anniversaries = const [],
    this.today,
    this.onSaveAnniversary,
    this.onDeleteAnniversary,
    this.onOpenDay,
    this.onOpenWall,
    this.onDeleteHighlight,
    this.contentHidden = false,
  });

  final List<DayRecord> days;
  final List<core.Anniversary> anniversaries;
  final DateTime? today;
  final Future<core.Anniversary> Function(core.Anniversary)? onSaveAnniversary;
  final Future<void> Function(core.Anniversary)? onDeleteAnniversary;
  final ValueChanged<DayRecord>? onOpenDay;
  final VoidCallback? onOpenWall;

  /// 长按删除高光。自动生成的在重新评估前保持删除，手动标记的直接取消（需求 8.3）。
  final ValueChanged<DayRecord>? onDeleteHighlight;

  /// 聊天记录不可见时隐藏总结与亮点（需求 8.3、12.4）。
  final bool contentHidden;

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  int _tab = 0;
  final ScrollController _timelineScroll = ScrollController();
  final ScrollController _highlightScroll = ScrollController();
  final PageStorageBucket _scrollStorage = PageStorageBucket();
  core.HighlightType? _filter;
  bool _searching = false;
  String _query = '';
  late final _overlay = DesignOverlay(() {
    if (mounted) setState(() {});
  });

  @override
  void dispose() {
    _timelineScroll.dispose();
    _highlightScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final all = autoHighlights(widget.days);
    if (_tab == 0) {
      return PageStorage(
        bucket: _scrollStorage,
        child: Column(
          children: [
            const LingAppBarLarge(title: '回忆'),
            _tabs(),
            Expanded(
              child: TimelinePage(
                scrollController: _timelineScroll,
                days: widget.days,
                anniversaries: widget.anniversaries,
                today: widget.today ?? DateTime.now(),
                contentHidden: widget.contentHidden,
                onOpenDay: widget.onOpenDay,
                onSave: widget.onSaveAnniversary,
                onDelete: widget.onDeleteAnniversary,
              ),
            ),
          ],
        ),
      );
    }
    if (useDesignSurface) return _design(palette, all);
    final hidden = widget.contentHidden;
    final active = hidden ? null : _filter;
    final query = _query.trim().toLowerCase();
    final shown = all
        .where(
          (entry) =>
              (active == null || entry.type == active) &&
              (query.isEmpty ||
                  entry.day.date.contains(query) ||
                  (!hidden &&
                      (entry.day.displaySummary ?? '').toLowerCase().contains(
                        query,
                      ))),
        )
        .toList();
    return PageStorage(
      bucket: _scrollStorage,
      child: Column(
        key: const ValueKey('memory-page'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LingAppBarLarge(
            title: '回忆',
            subtitle: all.isEmpty
                ? null
                : hidden
                ? '${shown.length} 条 · 内容已隐藏'
                : active != null
                ? '按类型筛选'
                : '${shown.length} 条 · 按日期倒序',
            actions: all.isEmpty
                ? []
                : [
                    IconButton(
                      tooltip: _searching ? '关闭搜索' : '搜索',
                      icon: Icon(
                        _searching ? Icons.close : Icons.search,
                        size: 20,
                      ),
                      onPressed: () => setState(() {
                        _searching = !_searching;
                        if (!_searching) _query = '';
                      }),
                    ),
                  ],
          ),
          _tabs(),
          Expanded(
            child: ListView(
              key: const PageStorageKey('highlight-list'),
              controller: _highlightScroll,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
              children: [
                if (all.isEmpty)
                  _empty(palette)
                else ...[
                  if (_searching)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        autofocus: true,
                        onChanged: (value) => setState(() => _query = value),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search, size: 18),
                          hintText: hidden ? '搜索日期' : '搜索日期或摘要',
                        ),
                      ),
                    ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _chip(
                          palette,
                          '全部',
                          active == null,
                          () => setState(() => _filter = null),
                        ),
                        if (!hidden)
                          for (final type in core.HighlightType.values)
                            _chip(
                              palette,
                              highlightTypeLabels[type]!,
                              active == type,
                              () => setState(() => _filter = type),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 9),
                  if (hidden)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: LingStatusBanner(
                        title: '聊天记录当前设为不可见',
                        description: '总结与类型标签已隐藏，日期、分数、天气与情绪照常展示。',
                        icon: Icons.lock_outline,
                      ),
                    ),
                  if (active != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Text(
                        '${highlightTypeLabels[active]} · 按日期倒序 · ${shown.length} 条',
                      ),
                    ),
                  if (shown.isEmpty) _noMatch(palette),
                  for (final entry in shown) _tile(palette, entry),
                  if (active != null) _priority(palette),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    final palette = LingTheme.of(context).palette;
    return Container(
      padding: const EdgeInsets.only(left: 18),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.outlineVariant)),
      ),
      child: Row(
        children: [
          for (final (index, label) in [(0, '时间线'), (1, '高光')])
            Padding(
              padding: const EdgeInsets.only(right: 22),
              child: InkWell(
                onTap: () => setState(() => _tab = index),
                child: Column(
                  children: [
                    SizedBox(
                      height: 42,
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            color: _tab == index
                                ? palette.onSurface
                                : palette.onSurfaceVariant,
                            fontWeight: _tab == index
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      height: 2.5,
                      width: 39,
                      color: _tab == index
                          ? palette.primary
                          : Colors.transparent,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _design(LingPalette palette, List<HighlightEntry> all) {
    final page = DesignPage('memories');
    final hidden = widget.contentHidden;
    final shown = all
        .where((entry) => hidden || _filter == null || entry.type == _filter)
        .toList();
    final body = all.isEmpty
        ? page.empty('还没有高光回忆', '', '去时间墙看看', widget.onOpenWall)
        : '<div class="chips scroll">'
              '${page.button('全部', () => setState(() => _filter = null), css: 'chip', selected: hidden || _filter == null)}'
              '${hidden ? '' : core.HighlightType.values.map((type) => page.button(highlightTypeLabels[type]!, () => setState(() => _filter = type), css: 'chip', selected: _filter == type)).join()}</div>'
              '${hidden ? '<div class="notice">聊天记录当前设为不可见</div>' : ''}'
              '${shown.isEmpty ? page.empty('没有该类型的高光回忆', '', '查看全部', () => setState(() => _filter = null), filtered: true) : '<div class="list hl-list">${shown.map((entry) => _highlightMarkup(page, entry)).join()}</div>'}';
    page.html =
        designHeader(
          '回忆',
          subtitle: '${shown.length} 条 · ${hidden ? '内容已隐藏' : '按日期倒序'}',
        ) +
        '<div class="content readable">$body</div>';
    _overlay.attach(page);
    return DesignSurface(page: page, theme: palette.theme);
  }

  String _highlightMarkup(DesignPage page, HighlightEntry entry) {
    final day = entry.day;
    final open = widget.onOpenDay;
    final hidden = widget.contentHidden;
    final tint = tintColor(dayTint(day));
    final weather = day.weather(const core.WeatherService());
    final intimacy = day.intimacyScore;
    final emotion = day.emotionScore;
    final level = intimacy == null || emotion == null
        ? ''
        : core.CoverService.levelOf(intimacy, emotion).name;
    final hold = widget.onDeleteHighlight == null
        ? null
        : () => _confirmDelete(day);
    return '<article class="hlcard" ${open == null ? '' : 'role="button" tabindex="0"'} '
        '${page.action(open == null ? null : () => open(day))} ${page.action(hold, event: 'hold')}>'
        '<div class="hl-cover" style="--c-base:$tint;--c-hi:var(--surf-c-high)">${designCover(day)}'
        '<span class="dc-veil"></span><span class="hl-lv">$level</span></div>'
        '<div class="hl-body"><div class="hl-top"><span class="hl-date num">${designText(day.date)}</span>'
        '${hidden ? '' : '<span class="hl-type">${designText(highlightTypeLabels[entry.type])}</span>'}</div>'
        '${hidden ? '<p class="hl-sum dim">内容已隐藏</p>' : '<p class="hl-sum">${designText(day.displaySummary)}</p>'}'
        '<div class="hl-meta"><span>${designWeather(weather)} ${weatherLabel(weather)}</span>'
        '<b>总分 ${scoreText(day.overallScore)} / 亲密度 ${scoreText(intimacy)}</b>'
        '<span>${designText(day.emotionType?.label)} ${scoreText(emotion)}</span></div></div>'
        '${hold == null ? '' : page.iconButton(designIcon('more'), '回忆操作', hold)}</article>';
  }

  Widget _chip(
    LingPalette palette,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: ValueKey('highlight-filter-$label'),
        label: Text(label),
        labelStyle: TextStyle(
          fontSize: 11,
          color: selected ? palette.onPrimary : palette.onSurface,
        ),
        visualDensity: VisualDensity.compact,
        showCheckmark: false,
        backgroundColor: palette.chipSurface,
        selectedColor: palette.selectedChip,
        side: BorderSide(
          color: selected ? Colors.transparent : palette.outlineVariant,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.chipRadius),
        ),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _tile(LingPalette palette, HighlightEntry entry) {
    final day = entry.day;
    final hidden = widget.contentHidden;
    final intimacy = day.intimacyScore;
    final emotion = day.emotionScore;
    final accent = palette.emotionColor(
      day.emotionType == null ? null : dayTint(day).family,
    );
    final label = hidden ? '已隐藏' : highlightTypeLabels[entry.type]!;
    return Card(
      key: ValueKey('highlight-${day.date}'),
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      color: palette.highlightCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        side: BorderSide(color: palette.highlightBorder),
      ),
      child: InkWell(
        onTap: () => widget.onOpenDay?.call(day),
        onLongPress: widget.onDeleteHighlight == null
            ? null
            : () => _confirmDelete(day),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                key: const ValueKey('memory-cover'),
                width: 86,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 96),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: palette.surfaceContainerHigh),
                      if (day.coverBytes case final bytes?
                          when bytes.isNotEmpty)
                        Image.memory(
                          Uint8List.fromList(bytes),
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox(),
                        ),
                      if (palette.isFrostedGlass)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [palette.coverShade, Colors.transparent],
                            ),
                          ),
                        )
                      else
                        ColoredBox(
                          color: accent.withValues(alpha: palette.emotionVeil),
                        ),
                      if (intimacy != null && emotion != null)
                        Positioned(
                          top: 5,
                          left: 5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: palette.coverLevelSurface,
                              borderRadius: BorderRadius.circular(
                                palette.isColorField ? 0 : 3,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              child: Text(
                                core.CoverService.levelOf(
                                  intimacy,
                                  emotion,
                                ).name,
                                style: TextStyle(
                                  fontFamily: palette.numberFont,
                                  fontSize: 9,
                                  fontWeight: palette.numberWeight,
                                  color: palette.coverLevelInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${day.month} 月 ${day.day.toString().padLeft(2, '0')} 日',
                            semanticsLabel: day.date,
                            style: TextStyle(
                              fontFamily: palette.numberFont,
                              fontSize: 12.5,
                              fontWeight: palette.numberWeight,
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: hidden
                                  ? Colors.transparent
                                  : palette.primaryContainer,
                              border: hidden
                                  ? Border.all(color: palette.outlineVariant)
                                  : null,
                              borderRadius: BorderRadius.circular(
                                palette.isColorField ? 0 : 999,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: hidden
                                      ? palette.onSurfaceVariant
                                      : palette.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      if (hidden || day.displaySummary != null)
                        Text(
                          hidden ? '内容已隐藏' : day.displaySummary!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.5,
                            color: hidden
                                ? palette.onSurfaceVariant
                                : palette.onSurface,
                          ),
                        ),
                      const Spacer(),
                      DefaultTextStyle.merge(
                        style: TextStyle(
                          fontSize: 10.5,
                          color: palette.onSurfaceVariant,
                        ),
                        child: Wrap(
                          spacing: 11,
                          runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            WeatherIcon(
                              day.weather(const core.WeatherService()),
                              size: 13,
                            ),
                            Text(
                              '${scoreText(day.overallScore)} / ${scoreText(intimacy)}',
                              semanticsLabel:
                                  '总分 ${scoreText(day.overallScore)}，亲密度 ${scoreText(intimacy)}',
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const SizedBox(width: 6, height: 6),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${day.emotionType?.label ?? '情绪'} ${scoreText(emotion)}',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _priority(LingPalette palette) {
    final rules = const core.HighlightService().thresholds;
    final descriptions = [
      '总分≥${core.HighlightService.overallTypeOverallAtLeast} 且情绪≥${core.HighlightService.overallTypeEmotionAtLeast} 且亲密≥${core.HighlightService.overallTypeIntimacyAtLeast}',
      '亲密度≥${core.HighlightService.highIntimacyAtLeast}',
      '情绪分≥${core.HighlightService.highEmotionAtLeast}',
      '有趣内容≥${rules.funMomentCountAtLeast} 条',
      '其余达标情况',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          '类型判定优先级',
          style: TextStyle(
            fontFamily: palette.displayFont,
            fontWeight: palette.displayWeight,
          ),
        ),
        for (final (index, type) in core.HighlightType.values.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Text('${index + 1}'),
            title: Text(highlightTypeLabels[type]!),
            subtitle: Text(descriptions[index]),
          ),
      ],
    );
  }

  Future<void> _confirmDelete(DayRecord day) async {
    final confirmed = useDesignSurface
        ? await _overlay.show<bool>(
            (page, close) => designConfirmation(
              page,
              title: '删除高光回忆',
              message: '确认删除 ${day.date} 的高光回忆？',
              notes: const [
                '该日聊天记录与评估数据保留',
                '删除后无法在回忆中恢复',
                '重新评估后，仍满足条件的日期可再次生成高光',
              ],
              onCancel: () => close(false),
              onConfirm: () => close(true),
            ),
          )
        : await showLingDialog<bool>(
            context: context,
            builder: (dialogContext) => LingStyledDialog(
              key: const ValueKey('highlight-delete-dialog'),
              title: const Text('删除高光回忆'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('确认删除 ${day.month} 月 ${day.day} 日的高光回忆？'),
                  const SizedBox(height: 10),
                  const Text('• 该日聊天记录与评估数据保持完整'),
                  const Text('• 删除后该条回忆无法恢复'),
                  const Text('• 重新评估后仍满足条件时，会重新自动生成'),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('取消'),
                ),
                TextButton(
                  key: const ValueKey('highlight-delete-confirm'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('删除'),
                ),
              ],
            ),
          );
    if (confirmed == true && mounted) widget.onDeleteHighlight?.call(day);
  }

  Widget _empty(LingPalette palette) {
    final rules = const core.HighlightService().thresholds;
    return KeyedSubtree(
      key: const ValueKey('memory-empty'),
      child: LingEmptyState(
        title: '还没有高光回忆',
        description:
            '总分达到 ${rules.highlightOverallAtLeast} 且情绪分达到 ${rules.highlightEmotionAtLeast}，或总分达到 ${rules.highlightOverallAlone} 的日期会自动成为高光回忆。',
        actions: [
          TextButton(onPressed: widget.onOpenWall, child: const Text('去时间墙看看')),
        ],
      ),
    );
  }

  Widget _noMatch(LingPalette palette) {
    return KeyedSubtree(
      key: const ValueKey('memory-no-match'),
      child: LingEmptyState(
        title: '没有该类型的高光回忆',
        description: '试着切换其他类型',
        kind: LingEmptyKind.filter,
        actions: [
          TextButton(
            key: const ValueKey('highlight-show-all'),
            onPressed: () => setState(() {
              _filter = null;
              _query = '';
              _searching = false;
            }),
            child: const Text('查看全部'),
          ),
        ],
      ),
    );
  }
}
