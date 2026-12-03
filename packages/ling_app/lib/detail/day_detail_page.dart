import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_components.dart';
import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../theme/ling_theme.dart';
import '../timewall/marks.dart';
import '../timewall/time_wall_data.dart';
import '../widgets/parts/ling_parts.dart';
import 'message_view.dart';
import 'native_message_bubble.dart';

/// 日详情。顶部是日期、天气与三个分数，下面是对话流，互动统计默认折叠。
class DayDetailPage extends StatefulWidget {
  const DayDetailPage({
    super.key,
    required this.record,
    required this.lines,
    required this.stats,
    this.perspective = 'me',
    required this.onBack,
    this.contentHidden = false,
    this.initialStatsExpanded = false,
    this.highlights = const [],
    this.funMoments = const [],
    this.observations = const {},
    this.onToggleFavorite,
    this.onEditSummary,
    this.onEditNote,
    this.onToggleHighlight,
    this.onReevaluate,
    this.onSyncDay,
    this.today,
  });

  final DayRecord record;
  final List<ChatLine> lines;
  final core.DayStats stats;
  final String perspective;
  final VoidCallback onBack;
  final bool contentHidden;
  final bool initialStatsExpanded;
  final List<String> highlights;
  final List<String> funMoments;
  final Map<String, List<String>> observations;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onEditSummary;
  final VoidCallback? onEditNote;
  final VoidCallback? onToggleHighlight;
  final VoidCallback? onReevaluate;
  final VoidCallback? onSyncDay;
  final String? today;

  @override
  State<DayDetailPage> createState() => _DayDetailPageState();
}

class _DayDetailPageState extends State<DayDetailPage> {
  late bool _statsOpen = widget.initialStatsExpanded;
  bool _conversationOpen = true;
  int _visibleMessages = 120;
  final GlobalKey _menuAnchor = GlobalKey();
  late final _overlay = DesignOverlay(() {
    if (mounted) setState(() {});
  });

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final record = widget.record;
    if (useDesignSurface) return _design(palette, record);
    return Column(
      key: ValueKey('day-detail-${record.date}'),
      children: [
        _bar(palette, record),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (!record.synced || record.messageCount == 0) ...[
                _emptyState(palette, record),
                if (!widget.contentHidden &&
                    record.note?.trim().isNotEmpty == true)
                  _note(palette, record.note!.trim()),
              ] else ...[
                _status(palette, record),
                _scores(palette, record),
                const SizedBox(height: 12),
                _stats(palette),
                const SizedBox(height: 16),
                if (widget.contentHidden)
                  Text(
                    '聊天记录当前设为不可见，可在设置中更改',
                    key: const ValueKey('content-hidden'),
                    style: TextStyle(color: palette.onSurfaceVariant),
                  )
                else ...[
                  _conversationHeader(palette),
                  if (_conversationOpen) ...[
                    const SizedBox(height: 8),
                    if (widget.lines.isEmpty)
                      Text(
                        '这天没有聊天记录',
                        key: const ValueKey('day-empty'),
                        style: TextStyle(color: palette.onSurfaceVariant),
                      )
                    else
                      for (final (index, line) in widget.lines.indexed)
                        NativeMessageBubble(
                          key: ValueKey('line-${line.id}'),
                          line: line,
                          previous: index == 0 ? null : widget.lines[index - 1],
                        ),
                  ],
                  if (record.note?.trim().isNotEmpty == true)
                    _note(palette, record.note!.trim()),
                  if (widget.highlights.isNotEmpty ||
                      widget.funMoments.isNotEmpty ||
                      widget.observations.isNotEmpty)
                    _highlights(palette),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _design(LingPalette palette, DayRecord record) {
    final page = DesignPage('day-${record.date}');
    final stats = widget.stats;
    final hidden = widget.contentHidden;
    final weather = const core.WeatherService().dayWeather(
      status: record.status,
      synced: record.synced,
      msgCount: record.messageCount,
      balance: stats.balance,
      overall: record.overallScore,
      emotion: record.emotionScore,
      intimacy: record.intimacyScore,
    );
    final active = record.synced && !record.isQuiet;
    final appActions =
        '<span id="detail-menu">${page.iconButton(designIcon('more'), '日详情操作', () => _showActions(record))}</span>';
    page.html =
        '${designHeader(record.date, subtitle: '${record.messageCount} 条消息', leading: page.iconButton(designIcon('back'), '返回', widget.onBack), actions: appActions)}'
        '<div class="content readable">${_assessment(page, record, weather, stats.balance)}'
        '${!active ? '' : '<section class="fold"><button type="button" class="foldhead${_statsOpen ? ' on' : ''}"'
                  ' aria-expanded="$_statsOpen" ${page.action(() => setState(() => _statsOpen = !_statsOpen))}>'
                  '<span class="fh-ic">${designIcon(_statsOpen ? 'chevD' : 'chevR', size: 15)}</span>'
                  '<span class="fh-tx"><b>互动统计</b><em>不经 AI · 即时可见</em></span><span class="fh-n num">12</span></button>'
                  '${_statsOpen ? '<div class="foldbody"><div class="statgrid">${_statisticsMarkup(stats)}</div></div>' : ''}</section>'}'
        '${hidden ? '<div class="notice">${designIcon('lock')}聊天记录当前设为不可见，可在设置中更改</div>' : _conversation(page, record)}'
        '${hidden || record.note?.trim().isNotEmpty != true ? '' : _noteMarkup(record.note!.trim())}'
        '</div>';
    _overlay.attach(page);
    return DesignSurface(page: page, theme: palette.theme);
  }

  Future<void> _showActions(DayRecord record) async {
    final callbacks = <(String, String, VoidCallback?)>[
      ('重新评估', 'refresh', widget.onReevaluate),
      (
        record.highlight ? '取消高光标记' : '标记为高光',
        'star4',
        widget.onToggleHighlight,
      ),
      if (!widget.contentHidden) ...[
        ('编辑总结', 'edit', widget.onEditSummary),
        (record.hasNote ? '编辑小本本' : '添加小本本', 'note', widget.onEditNote),
      ],
      (record.favorite ? '取消收藏' : '收藏这一天', 'mark', widget.onToggleFavorite),
    ];
    final action = await _overlay.show<VoidCallback>(
      (page, close) => designActionPanel(
        page,
        title: '${record.date} · 操作',
        anchor: 'detail-menu',
        placement: 'below-end',
        wide: MediaQuery.sizeOf(context).width >= 768,
        close: close,
        items: [
          for (final (label, icon, callback) in callbacks)
            if (callback != null)
              (
                value: callback,
                label: label,
                icon: icon,
                detail: null,
                danger: false,
              ),
        ],
      ),
    );
    if (mounted) action?.call();
  }

  String _assessment(
    DesignPage page,
    DayRecord day,
    core.WeatherType weather,
    int? balance,
  ) {
    String banner(
      String tone,
      String icon,
      String title,
      String detail, {
      String? action,
    }) =>
        '<div class="stbar $tone" role="status"><span class="st-ic">${designIcon(icon)}</span>'
        '<div class="st-tx"><b>$title</b><span>$detail</span></div>'
        '${action == null ? '' : page.button(action, widget.onReevaluate, css: 'btn sm fill')}</div>';
    if (!day.synced) return banner('info', 'sync', '该日未同步', '完成同步后可查看该日记录');
    if (day.messageCount == 0) return banner('info', 'cal', '当日无消息', '该日已经同步');
    if (day.status == core.EvaluationStatus.RUNNING) {
      return '${banner('run', 'clock', '评估中…', '互动统计与对话已可查看')}'
          '<div class="card"><h2 class="sec-ttl">评估结果</h2><div class="skel" aria-hidden="true">'
          '<i class="tall"></i><i class="w7"></i><i class="w5"></i><i class="w4"></i></div></div>';
    }
    final status = switch (day.status) {
      core.EvaluationStatus.FAILED => banner(
        'err',
        'warn',
        '评估失败',
        '可继续查看对话与互动统计',
        action: '重试评估',
      ),
      core.EvaluationStatus.STALE => banner(
        'warn',
        'refresh',
        '待重评',
        '当前显示上次成功评估的结果',
        action: '重新评估',
      ),
      _ => '',
    };
    final overall = day.overallScore;
    final summary = widget.contentHidden ? null : day.displaySummary;
    final title = summary ?? (overall == null ? '暂无评估结果' : '日评估');
    String bar(String label, int? value) =>
        '<div class="bar-row"><span>$label</span><span class="bar-track">'
        '${value == null ? '' : '<span style="width:${value.clamp(0, 100)}%" class="bar-fill"></span>'}'
        '</span><span class="num">${scoreText(value)}</span></div>';
    return '$status<section class="card evalcard"><div class="ev-top">'
        '<div class="ring" style="--p:${overall?.clamp(0, 100) ?? 0}"><div><b>${scoreText(overall)}</b><i>总分</i></div></div>'
        '<div class="ev-meta"><p class="ev-sum">${designText(title)}</p><div class="ev-tags">'
        '<span class="pill">${designWeather(weather)}${weatherLabel(weather)}</span>'
        '${day.emotionType == null ? '' : '<span class="pill">${designText(day.emotionType!.label)}</span>'}</div></div></div>'
        '<div class="bars">${bar('亲密度', day.intimacyScore)}${bar('情绪分', day.emotionScore)}${bar('沟通比', balance)}</div>'
        '${weather != core.WeatherType.FOG ? '' : '<div class="notice warn">${designWeather(weather)}这天的对话偏单向</div>'}</section>';
  }

  String _statisticsMarkup(core.DayStats stats) {
    final mine = widget.perspective == 'ta' ? 'ta' : 'me';
    final other = widget.perspective == 'ta' ? 'me' : 'ta';
    String average(int? characters, int? count) =>
        characters == null || count == null || count == 0
        ? '--'
        : (characters / count).toStringAsFixed(1);
    String clock(num? seconds) {
      if (seconds == null) return '--';
      final stamp = DateTime.fromMillisecondsSinceEpoch(
        (seconds * 1000).round(),
      ).toLocal();
      return '${stamp.hour.toString().padLeft(2, '0')}:${stamp.minute.toString().padLeft(2, '0')}';
    }

    return [
      ('消息总条数', scoreText(stats.messageCount)),
      ('中文总字数', scoreText(stats.charCount)),
      ('我的条数', scoreText(stats.countBySide[mine])),
      ('TA的条数', scoreText(stats.countBySide[other])),
      ('我中文字数', scoreText(stats.charsBySide[mine])),
      ('TA中文字数', scoreText(stats.charsBySide[other])),
      ('平均每条中文字数', average(stats.charCount, stats.messageCount)),
      (
        '双方平均中文字数',
        '${average(stats.charsBySide[mine], stats.countBySide[mine])} / ${average(stats.charsBySide[other], stats.countBySide[other])}',
      ),
      (
        '首末消息',
        '${clock(stats.firstMessageAt)} — ${clock(stats.lastMessageAt)}',
      ),
      ('连续对话段数', scoreText(stats.segmentCount)),
      ('最长连续对话', scoreText(stats.longestSegmentLength)),
      (
        '回复间隔中位数',
        stats.replyGapMedianSeconds == null
            ? '--'
            : '${stats.replyGapMedianSeconds!.round()} 秒',
      ),
    ].map((entry) => _statMarkup(entry.$1, entry.$2)).join();
  }

  String _statMarkup(String label, String value) =>
      '<div class="statcell"><i>${designText(label)}</i><b class="num">${designText(value)}</b></div>';

  String _conversation(DesignPage page, DayRecord record) {
    final lines = widget.lines;
    final html = StringBuffer();
    if (widget.highlights.isNotEmpty ||
        widget.funMoments.isNotEmpty ||
        widget.observations.isNotEmpty) {
      html.write(
        '<section class="card flat"><h2 class="sec-ttl">亮点与有趣内容</h2><ul>',
      );
      for (final item in [
        ...widget.highlights,
        ...widget.funMoments,
        for (final entry in widget.observations.entries)
          for (final value in entry.value) '${entry.key}: $value',
      ]) {
        html.write('<li>${designText(item)}</li>');
      }
      html.write('</ul></section>');
    }
    html.write(
      '<section class="fold"><button type="button" class="foldhead${_conversationOpen ? ' on' : ''}"'
      ' aria-expanded="$_conversationOpen" ${page.action(() => setState(() => _conversationOpen = !_conversationOpen))}>'
      '<span class="fh-ic">${designIcon(_conversationOpen ? 'chevD' : 'chevR', size: 15)}</span>'
      '<span class="fh-tx"><b>对话流</b><em>${lines.length} 条消息</em></span>'
      '<span class="fh-n num">${lines.length}</span></button></section>',
    );
    if (!_conversationOpen) return html.toString();
    if (lines.isEmpty) {
      html.write('<p class="hint">${record.synced ? '这天没有聊天记录' : '该日未同步'}</p>');
    } else {
      html.write('<div class="msgs">');
      ChatLine? previous;
      for (final line in lines.take(_visibleMessages)) {
        html.write(_messageMarkup(line, previous));
        previous = line;
      }
      html.write('</div>');
      if (_visibleMessages < lines.length) {
        html.write(
          page.button('加载更多消息', () => setState(() => _visibleMessages += 120)),
        );
      }
    }
    return html.toString();
  }

  String _noteMarkup(String note) =>
      '<section class="card flat"><h2 class="sec-ttl">小本本</h2>'
      '<p class="readonly">${designText(note)}</p></section>';

  String _messageMarkup(ChatLine line, ChatLine? previous) {
    if (line.centered && !line.unsupported) {
      final prefix = line.kind == core.MessageType.CALL && line.time.isNotEmpty
          ? '${designText(line.time)} · '
          : '';
      return '<p class="sysline">$prefix${designText(line.text)}</p>';
    }
    final grouped =
        previous != null &&
        !previous.centered &&
        previous.mine == line.mine &&
        previous.time == line.time;
    return '<div class="msg${line.mine ? ' me' : ''}${grouped ? ' grp' : ''}">'
        '${grouped ? '' : '<span class="mt num">${designText(line.time)}</span><span class="av">${line.mine ? '我' : 'TA'}</span>'}'
        '${_messageBubbleMarkup(line)}</div>';
  }

  String _messageBubbleMarkup(ChatLine line) {
    final content = designText(line.text);
    if (line.unsupported) return '<div class="bub unsupported">$content</div>';
    if (line.quoteSummary != null) {
      final author = line.quoteAuthor == null
          ? ''
          : '<b>${designText(line.quoteAuthor)}</b>';
      return '<div class="bub quote"><span class="q-bar">$author<em>${designText(line.quoteSummary)}</em></span>'
          '<span class="q-tx">$content</span></div>';
    }
    final meta = designText(line.meta);
    return switch (line.kind) {
      core.MessageType.IMAGE => _mediaMarkup(content, meta, video: false),
      core.MessageType.VIDEO => _mediaMarkup(content, meta, video: true),
      core.MessageType.VOICE =>
        '<div class="bub voice">${designIcon('voice', size: 15)}<b>$content</b>'
            '${meta.isEmpty ? '' : '<em class="num">$meta</em>'}</div>',
      core.MessageType.STICKER =>
        '<div class="bub sticker">${designIcon('sticker', size: 20)}<b>$content</b></div>',
      core.MessageType.LINK => _messageCardMarkup(
        content,
        meta,
        icon: 'link',
        label: '链接',
      ),
      core.MessageType.FILE => _messageCardMarkup(
        content,
        meta,
        icon: 'file',
        label: '文件',
      ),
      core.MessageType.LOCATION => _messageCardMarkup(
        content,
        meta,
        icon: 'pin',
        label: '位置',
      ),
      core.MessageType.TRANSFER => _messageCardMarkup(
        content,
        meta,
        icon: 'pay',
        label: '转账',
      ),
      core.MessageType.RED_PACKET => _messageCardMarkup(
        content,
        meta,
        icon: 'packet',
        label: '红包',
      ),
      _ => '<div class="bub">$content</div>',
    };
  }

  String _mediaMarkup(String content, String meta, {required bool video}) =>
      '<div class="bub media ${video ? 'video' : 'image'}">'
      '<span class="md-ph">${designIcon(video ? 'play' : 'image', size: 16)}</span>'
      '<span class="md-lb">$content${meta.isEmpty ? '' : '<em class="num">${video ? '▶ ' : ''}$meta</em>'}</span></div>';

  String _messageCardMarkup(
    String content,
    String meta, {
    required String icon,
    required String label,
  }) =>
      '<div class="bub mcard"><span class="mc-ic">${designIcon(icon, size: 16)}</span>'
      '<span class="mc-tx"><b>$content</b>${meta.isEmpty ? '' : '<em>$meta</em>'}</span>'
      '<span class="mc-k">$label</span></div>';

  Widget _highlights(LingPalette palette) {
    return Padding(
      key: const ValueKey('detail-highlights'),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '亮点与有趣内容',
            style: TextStyle(
              fontFamily: palette.displayFont,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (final item in widget.highlights)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                '亮点 · $item',
                style: TextStyle(color: palette.onSurface),
              ),
            ),
          for (final item in widget.funMoments)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(
                '有趣 · $item',
                style: TextStyle(color: palette.onSurfaceVariant),
              ),
            ),
          for (final entry in widget.observations.entries) ...[
            Text(
              entry.key,
              style: TextStyle(
                color: palette.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            for (final value in entry.value)
              Padding(
                padding: const EdgeInsets.only(top: 5, bottom: 7),
                child: Text(
                  value,
                  style: TextStyle(color: palette.onSurfaceVariant),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _conversationHeader(LingPalette palette) => Material(
    color: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(palette.cardRadius),
      side: BorderSide(color: palette.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: const ValueKey('conversation-fold'),
      onTap: () => setState(() => _conversationOpen = !_conversationOpen),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Icon(
              _conversationOpen
                  ? Icons.keyboard_arrow_down
                  : Icons.chevron_right,
              size: 19,
              color: palette.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '对话流',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${widget.lines.length} 条消息',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _note(LingPalette palette, String note) => Padding(
    key: const ValueKey('detail-note'),
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '小本本',
          style: TextStyle(
            fontFamily: palette.displayFont,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Text(note, style: TextStyle(color: palette.onSurface, height: 1.5)),
      ],
    ),
  );

  Widget _bar(LingPalette palette, DayRecord record) => KeyedSubtree(
    key: const ValueKey('day-detail-date'),
    child: LingAppBarLarge(
      title: '${record.month} 月 ${record.day} 日',
      subtitle:
          '${const ['周一', '周二', '周三', '周四', '周五', '周六', '周日'][DateTime.parse(record.date).weekday - 1]} · ${record.messageCount} 条消息 · ${_statusLabel(record)}',
      leading: IconButton(
        key: const ValueKey('back'),
        tooltip: '返回',
        onPressed: widget.onBack,
        icon: const Icon(Icons.arrow_back),
      ),
      actions: [
        KeyedSubtree(
          key: _menuAnchor,
          child: IconButton(
            key: const ValueKey('day-action-menu'),
            tooltip: '日详情操作',
            onPressed: () => _showNativeActions(record),
            icon: const Icon(Icons.more_horiz),
          ),
        ),
      ],
    ),
  );

  bool _isTodayPending(DayRecord record) =>
      (record.status == null ||
          record.status == core.EvaluationStatus.PENDING) &&
      record.date ==
          (widget.today ?? DateTime.now().toIso8601String().substring(0, 10));

  String _statusLabel(DayRecord record) {
    if (!record.synced) return '未同步';
    if (record.messageCount == 0) return '无消息';
    if (_isTodayPending(record)) return '进行中';
    return switch (record.status) {
      core.EvaluationStatus.SUCCESS => '已评估',
      core.EvaluationStatus.RUNNING => '评估中',
      core.EvaluationStatus.FAILED => '评估失败',
      core.EvaluationStatus.STALE => '待重评',
      _ => '待评估',
    };
  }

  Future<void> _showNativeActions(DayRecord record) async {
    final hasMessages = record.synced && record.messageCount > 0;
    final canReevaluate =
        hasMessages &&
        record.status != core.EvaluationStatus.RUNNING &&
        !_isTodayPending(record);
    final actions = <(String, String, IconData, VoidCallback?)>[
      if (!record.synced) ('sync', '同步这一天', Icons.sync, widget.onSyncDay),
      if (hasMessages)
        (
          'reevaluate',
          '重新评估',
          Icons.refresh,
          canReevaluate ? widget.onReevaluate : null,
        ),
      if (!widget.contentHidden && hasMessages)
        (
          'highlight',
          record.highlight ? '取消高光标记' : '标记为高光',
          Icons.auto_awesome_outlined,
          widget.onToggleHighlight,
        ),
      if (!widget.contentHidden) ...[
        ('summary', '编辑总结', Icons.edit_outlined, widget.onEditSummary),
        if (record.synced)
          (
            'note',
            record.hasNote ? '编辑小本本' : '添加小本本',
            Icons.note_alt_outlined,
            widget.onEditNote,
          ),
      ],
      if (hasMessages)
        (
          'favorite',
          record.favorite ? '取消收藏' : '收藏这一天',
          Icons.bookmark_border,
          widget.onToggleFavorite,
        ),
    ];
    final String? selected;
    if (MediaQuery.sizeOf(context).width >= 768) {
      final button =
          _menuAnchor.currentContext!.findRenderObject()! as RenderBox;
      final overlay =
          Overlay.of(context).context.findRenderObject()! as RenderBox;
      final rect =
          button.localToGlobal(Offset.zero, ancestor: overlay) & button.size;
      selected = await showMenu<String>(
        context: context,
        position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
        color: LingTheme.of(context).palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: LingTheme.of(context).palette.outline),
        ),
        items: [
          for (final (id, label, icon, callback) in actions)
            PopupMenuItem(
              value: id,
              enabled: callback != null,
              child: Row(
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 10),
                  Text(label),
                ],
              ),
            ),
        ],
      );
    } else {
      selected = await LingSheetHost.show<String>(
        context: context,
        builder: (sheetContext) => Column(
          key: const ValueKey('day-actions-sheet'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${record.month} 月 ${record.day} 日 · 操作',
                  style: TextStyle(
                    fontFamily: LingTheme.of(sheetContext).palette.displayFont,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final (id, label, icon, callback) in actions)
                      ListTile(
                        key: ValueKey('day-action-$id'),
                        leading: Icon(icon),
                        title: Text(label),
                        enabled: callback != null,
                        onTap: callback == null
                            ? null
                            : () => Navigator.of(sheetContext).pop(id),
                      ),
                  ],
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('取消'),
            ),
          ],
        ),
      );
    }
    if (!mounted || selected == null) return;
    for (final (id, _, _, callback) in actions) {
      if (id == selected) {
        callback?.call();
        return;
      }
    }
  }

  Widget _emptyState(LingPalette palette, DayRecord record) {
    final synced = record.synced;
    return Padding(
      key: const ValueKey('day-empty-state'),
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(
            synced
                ? Icons.event_available_outlined
                : Icons.cloud_download_outlined,
            size: 42,
            color: palette.primary,
          ),
          const SizedBox(height: 14),
          Text(
            synced ? '这天没有聊天记录' : '这天还没有同步',
            key: const ValueKey('day-empty'),
            style: TextStyle(
              fontFamily: palette.displayFont,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            synced ? '该日期已同步，文件内消息为空' : '该日期在服务端存在，本地尚未拉取',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!synced)
                FilledButton.icon(
                  onPressed: widget.onSyncDay,
                  icon: const Icon(Icons.sync, size: 18),
                  label: const Text('同步这一天'),
                ),
              if (!widget.contentHidden) ...[
                OutlinedButton(
                  onPressed: widget.onEditSummary,
                  child: const Text('写一句话总结'),
                ),
                if (synced)
                  OutlinedButton(
                    onPressed: widget.onEditNote,
                    child: Text(record.hasNote ? '编辑小本本' : '添加小本本'),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _scores(LingPalette palette, DayRecord record) {
    if (record.status == core.EvaluationStatus.RUNNING) {
      return _assessmentPlaceholder(
        palette,
        key: const ValueKey('evaluation-skeleton'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final width in [84.0, 210.0, 168.0, 126.0])
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Container(
                  width: width,
                  height: 12,
                  decoration: BoxDecoration(
                    color: palette.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    if (record.status == core.EvaluationStatus.FAILED &&
        record.overallScore == null &&
        record.intimacyScore == null &&
        record.emotionScore == null) {
      return _assessmentPlaceholder(
        palette,
        child: Text(
          '本次没有评估结果',
          style: TextStyle(color: palette.onSurfaceVariant),
        ),
      );
    }
    if (_isTodayPending(record)) {
      return Container(
        key: const ValueKey('day-scores'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(color: palette.outlineVariant),
          borderRadius: BorderRadius.circular(palette.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '评估结果',
              style: TextStyle(
                fontFamily: palette.displayFont,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '天气 · 待评估    情绪 · 待评估',
              style: TextStyle(color: palette.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            const Text('总分 --    亲密度 --'),
          ],
        ),
      );
    }
    final weather = const core.WeatherService().dayWeather(
      status: record.status,
      synced: record.synced,
      msgCount: record.messageCount,
      balance: widget.stats.balance,
      overall: record.overallScore,
      emotion: record.emotionScore,
      intimacy: record.intimacyScore,
    );
    return Container(
      key: const ValueKey('day-scores'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(palette.cardRadius),
        border: Border.all(color: palette.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: (record.overallScore ?? 0).clamp(0, 100) / 100,
                        strokeWidth: 5,
                        backgroundColor: palette.surfaceContainerHigh,
                        color: palette.primary,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${record.overallScore ?? '--'}',
                          key: const ValueKey('score-总分'),
                          style: TextStyle(
                            fontFamily: palette.numberFont,
                            fontWeight: palette.numberWeight,
                            fontSize: 22,
                          ),
                        ),
                        const Text('总分', style: TextStyle(fontSize: 10)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.contentHidden
                          ? '日评估'
                          : record.displaySummary ?? '暂无评估结果',
                      style: TextStyle(
                        fontFamily: palette.displayFont,
                        fontWeight: palette.displayWeight,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _assessmentChip(
                          palette,
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              WeatherIcon(weather, size: 14),
                              const SizedBox(width: 4),
                              Text(weatherLabel(weather)),
                            ],
                          ),
                        ),
                        if (record.emotionType != null)
                          _assessmentChip(
                            palette,
                            Text(record.emotionType!.label),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _scoreBar(palette, '亲密度', record.intimacyScore),
          _scoreBar(palette, '情绪分', record.emotionScore),
          _scoreBar(palette, '沟通比', widget.stats.balance),
          if (weather == core.WeatherType.FOG)
            Text('这天的对话偏单向', style: TextStyle(color: palette.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _assessmentPlaceholder(
    LingPalette palette, {
    Key? key,
    required Widget child,
  }) => Container(
    key: key,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: palette.surface,
      border: Border.all(color: palette.outlineVariant),
      borderRadius: BorderRadius.circular(palette.cardRadius),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '评估结果',
          style: TextStyle(
            fontFamily: palette.displayFont,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        child,
      ],
    ),
  );

  Widget _assessmentChip(LingPalette palette, Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: palette.surfaceContainerLow,
      border: Border.all(color: palette.outlineVariant),
      borderRadius: BorderRadius.circular(palette.chipRadius),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(fontSize: 11),
      child: child,
    ),
  );

  Widget _scoreBar(LingPalette palette, String label, int? value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        SizedBox(
          width: 54,
          child: Text(
            label,
            style: TextStyle(fontSize: 11, color: palette.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: LinearProgressIndicator(
            value: value == null ? 0 : value.clamp(0, 100) / 100,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            backgroundColor: palette.surfaceContainerHigh,
            color: palette.primary,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 26,
          child: Text(
            '${value ?? '--'}',
            key: ValueKey('score-$label'),
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: palette.numberFont, fontSize: 12),
          ),
        ),
      ],
    ),
  );

  Widget _status(LingPalette palette, DayRecord record) {
    final (title, detail, icon, retry) = switch (record) {
      _ when _isTodayPending(record) => (
        '今天还在进行中',
        '评估在次日生成，今天先看聊天与统计',
        Icons.schedule,
        false,
      ),
      _ when !record.synced => ('该日未同步', '完成同步后可查看该日记录', Icons.sync, false),
      _ when record.messageCount == 0 => (
        '当日无消息',
        '该日已经同步',
        Icons.event_available_outlined,
        false,
      ),
      _ when record.status == core.EvaluationStatus.RUNNING => (
        '评估中…',
        '互动统计与对话已可查看',
        Icons.schedule,
        false,
      ),
      _ when record.status == core.EvaluationStatus.FAILED => (
        '评估失败',
        '可继续查看对话与互动统计',
        Icons.error_outline,
        true,
      ),
      _ when record.status == core.EvaluationStatus.STALE => (
        '待重评',
        '当前显示上次成功评估的结果',
        Icons.refresh,
        true,
      ),
      _ => ('', '', Icons.info_outline, false),
    };
    if (title.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: palette.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.cardRadius * .6),
          side: BorderSide(color: palette.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: palette.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      detail,
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (retry)
                TextButton(
                  onPressed: widget.onReevaluate,
                  child: Text(
                    record.status == core.EvaluationStatus.FAILED
                        ? '重试评估'
                        : '重新评估',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stats(LingPalette palette) {
    final stats = widget.stats;
    final mine = widget.perspective == 'ta' ? 'ta' : 'me';
    final other = widget.perspective == 'ta' ? 'me' : 'ta';
    String average(int? chars, int? count) =>
        chars == null || count == null || count == 0
        ? '--'
        : (chars / count).toStringAsFixed(1);
    String clock(num? seconds) {
      if (seconds == null) return '--';
      final time = DateTime.fromMillisecondsSinceEpoch((seconds * 1000).round())
          .toLocal();
      return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }

    final entries = <(String, String)>[
      ('消息总条数', '${stats.messageCount}'),
      ('中文总字数', '${stats.charCount ?? '--'}'),
      ('我的条数', '${stats.countBySide[mine] ?? '--'}'),
      ('TA的条数', '${stats.countBySide[other] ?? '--'}'),
      ('我中文字数', '${stats.charsBySide[mine] ?? '--'}'),
      ('TA中文字数', '${stats.charsBySide[other] ?? '--'}'),
      ('平均每条中文字数', average(stats.charCount, stats.messageCount)),
      (
        '双方平均中文字数',
        '${average(stats.charsBySide[mine], stats.countBySide[mine])} / ${average(stats.charsBySide[other], stats.countBySide[other])}',
      ),
      (
        '首末消息',
        '${clock(stats.firstMessageAt)} — ${clock(stats.lastMessageAt)}',
      ),
      ('连续对话段数', '${stats.segmentCount ?? '--'}'),
      ('最长连续对话', '${stats.longestSegmentLength ?? '--'}'),
      (
        '回复间隔中位数',
        stats.replyGapMedianSeconds == null
            ? '--'
            : '${stats.replyGapMedianSeconds!.round()} 秒',
      ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(palette.cardRadius),
        border: Border.all(color: palette.outlineVariant),
      ),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(palette.cardRadius),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: const ValueKey('stats-fold'),
          initiallyExpanded: _statsOpen,
          onExpansionChanged: (open) => setState(() => _statsOpen = open),
          leading: Icon(
            _statsOpen ? Icons.keyboard_arrow_down : Icons.chevron_right,
            size: 19,
          ),
          title: const Text(
            '互动统计',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '12 项 · 不经 AI · 即时可见',
            style: TextStyle(fontSize: 10.5, color: palette.onSurfaceVariant),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: palette.primaryContainer,
              borderRadius: BorderRadius.circular(palette.chipRadius),
            ),
            child: Text(
              '12',
              style: TextStyle(fontSize: 11, color: palette.onPrimaryContainer),
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: LayoutBuilder(
                builder: (context, constraints) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, value) in entries)
                      _cell(
                        palette,
                        label,
                        value,
                        (constraints.maxWidth - 8) / 2,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(LingPalette palette, String label, String value, double width) {
    return Container(
      width: width,
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        borderRadius: BorderRadius.circular(palette.cardRadius * .45),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, color: palette.onSurfaceVariant),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: palette.numberFont,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: palette.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
