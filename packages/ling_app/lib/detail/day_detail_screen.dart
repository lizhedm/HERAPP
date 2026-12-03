import 'package:material_ui/material_ui.dart';
import 'package:ling_core/ling_core.dart' as core;

import '../api/ling_client.dart';
import '../theme/ling_theme.dart';
import '../edit/day_edit.dart';
import '../timewall/time_wall_data.dart';
import 'day_detail_loader.dart';
import 'day_detail_page.dart';

/// 进入日详情时拉取日文件。失败可重试，令牌失效时提示去设置页。
class DayDetailScreen extends StatefulWidget {
  const DayDetailScreen({
    super.key,
    required this.record,
    required this.client,
    required this.onBack,
    this.contentHidden = false,
    this.initialStatsExpanded = false,
    this.formContext = '',
    this.onChanged,
    this.onSyncDay,
    this.today,
    DayDetailLoader? loader,
  }) : _loader = loader;

  final DayRecord record;
  final LingClient client;
  final VoidCallback onBack;
  final bool contentHidden;
  final bool initialStatsExpanded;
  final String formContext;
  final ValueChanged<DayRecord>? onChanged;
  final Future<void> Function(String date)? onSyncDay;
  final String? today;
  final DayDetailLoader? _loader;

  @override
  State<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends State<DayDetailScreen> {
  late final DayDetailLoader _loader =
      widget._loader ?? DayDetailLoader(widget.client);
  DayDetail? _detail;
  bool _loading = false;
  Object? _error;
  late DayRecord _record = widget.record;

  @override
  void initState() {
    super.initState();
    if (widget.record.synced) _load();
  }

  @override
  void didUpdateWidget(covariant DayDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.record != oldWidget.record) {
      _record = widget.record;
      if (!_record.synced) _detail = null;
    }
  }

  Future<void> _syncDay() async {
    final sync = widget.onSyncDay;
    if (sync == null || _loading) return;
    setState(() => _loading = true);
    try {
      await sync(_record.date);
      if (!mounted) return;
      _loading = false;
      await _load();
      if (_error != null) throw _error!;
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('单日同步失败，请稍后重试')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _update(DayRecord day) {
    setState(() => _record = day);
    widget.onChanged?.call(day);
  }

  Future<void> _editSummary() async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => TextEditPage(
          title: '编辑总结',
          subtitle: _record.date,
          formContext: widget.formContext,
          initial: _record.userSummary ?? _record.aiSummary ?? '',
          limit: 120,
          limitHint: '总结不超过 120 字',
          abandonPrompt: '总结尚未保存，确认放弃修改？',
          restoreText: _record.aiSummary ?? '',
        ),
      ),
    );
    if (saved == null) return;
    final ai = (_record.aiSummary ?? '').trim();
    _update(
      _record.copyWith(
        userSummary: saved,
        clearUserSummary: saved.trim().isEmpty || saved.trim() == ai,
      ),
    );
  }

  Future<void> _editNote() async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => TextEditPage(
          title: '小本本',
          subtitle: _record.date,
          formContext: widget.formContext,
          initial: _record.note ?? '',
          limit: 200,
          limitHint: '小本本不超过 200 字',
          abandonPrompt: '小本本尚未保存，确认放弃修改？',
        ),
      ),
    );
    if (saved == null) return;
    _update(
      saved.trim().isEmpty
          ? _record.copyWith(clearNote: true)
          : _record.copyWith(note: saved.trim()),
    );
  }

  Future<void> _reevaluate() async {
    try {
      await widget.client.enqueueEvaluation(widget.record.date, force: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已加入重新评估队列')));
    } on ApiException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('重新评估失败，请稍后重试')));
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    setState(() => _error = null);
    try {
      final date = widget.record.date;
      if (widget.client.storage == null) {
        final detail = await _loader.load(date);
        if (mounted) setState(() => _detail = detail);
        return;
      }
      final cached = await widget.client.cachedDayFile(date);
      if (!mounted) return;
      DayFileDto? usable;
      if (cached != null) {
        try {
          final detail = _loader.present(cached);
          usable = cached;
          setState(() => _detail = detail);
        } on FormatException {
          // Ignore old malformed cache entries and fetch a fresh copy.
        }
        if (usable?.fileHash != null &&
            usable!.fileHash == widget.record.fileHash)
          return;
        if (usable != null) await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted) return;
      final updated = await widget.client.refreshDayFile(
        date,
        knownHash: usable?.fileHash,
      );
      if (!mounted || updated == null) return;
      if (usable?.fileHash != null && usable!.fileHash == updated.fileHash)
        return;
      final detail = _loader.present(updated);
      setState(() => _detail = detail);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    if (detail != null || !_record.synced) {
      final shown =
          detail ??
          DayDetail(
            lines: const [],
            stats: const core.StatsService().compute(
              const [],
              sides: ('me', 'ta'),
            ),
          );
      return DayDetailPage(
        record: _record,
        lines: shown.lines,
        stats: shown.stats,
        perspective: widget.client.perspective,
        onBack: widget.onBack,
        contentHidden: widget.contentHidden,
        initialStatsExpanded: widget.initialStatsExpanded,
        onToggleFavorite: () =>
            _update(_record.copyWith(favorite: !_record.favorite)),
        onEditSummary: () => _editSummary(),
        onEditNote: () => _editNote(),
        onToggleHighlight: () =>
            _update(_record.copyWith(highlight: !_record.highlight)),
        highlights: _record.highlights,
        funMoments: _record.funMoments,
        observations: _record.observations,
        onReevaluate: () => _reevaluate(),
        onSyncDay: widget.onSyncDay == null || _loading
            ? null
            : () => _syncDay(),
        today: widget.today,
      );
    }
    final palette = LingTheme.of(context).palette;
    return Column(
      key: ValueKey('day-detail-${widget.record.date}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          key: const ValueKey('back'),
          tooltip: '返回',
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        if (_error != null)
          _failure(palette)
        else
          const Expanded(
            child: Center(
              child: CircularProgressIndicator(key: ValueKey('day-loading')),
            ),
          ),
      ],
    );
  }

  Widget _failure(LingPalette palette) {
    final unauthorized =
        _error is ApiException && (_error as ApiException).unauthorized;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            unauthorized ? '访问令牌无效，请到设置页更新' : '这一天的记录加载失败',
            key: const ValueKey('day-error'),
            style: TextStyle(color: palette.onSurface),
          ),
          if (!unauthorized)
            TextButton(onPressed: _load, child: const Text('重试')),
        ],
      ),
    );
  }
}
