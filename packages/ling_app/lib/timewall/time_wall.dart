import 'package:flutter/foundation.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/ling_client.dart';
import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../detail/day_detail_screen.dart';
import '../edit/day_edit.dart';
import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';
import 'month_view.dart';
import 'time_wall_design.dart';
import 'time_wall_data.dart';
import 'year_view.dart';

/// 时间墙的四个层级：年视图 → 月份选择页 → 月视图 → 日详情（需求 2.3）。
enum TimeWallLevel { year, monthPicker, month, day }

/// 时间墙导航栈。返回时回到上一层级；滚动位置由页面各自的 [ScrollController] 持有，
/// 页面留在树上时位置自然保留。
class TimeWallRoute {
  const TimeWallRoute.year()
    : level = TimeWallLevel.year,
      year = null,
      month = null,
      date = null;
  const TimeWallRoute.monthPicker(this.year)
    : level = TimeWallLevel.monthPicker,
      month = null,
      date = null;
  const TimeWallRoute.month(this.year, this.month)
    : level = TimeWallLevel.month,
      date = null;
  const TimeWallRoute.day(this.date)
    : level = TimeWallLevel.day,
      year = null,
      month = null;
  const TimeWallRoute.monthWeek(this.year, this.month, this.date)
    : level = TimeWallLevel.month;

  final TimeWallLevel level;
  final int? year;
  final int? month;
  final String? date;
}

/// 时间墙。数据由调用方传入，本组件只负责层级导航与卡片状态的生命周期。
class TimeWall extends StatefulWidget {
  const TimeWall({
    super.key,
    required this.days,
    this.anniversaries = const [],
    required this.theme,
    this.defaultCardState = core.CardState.COVER,
    this.initialStatsExpanded = false,
    this.onOpenSettings,
    this.client,
    this.contentHidden = false,
    this.onDayChanged,
    this.onSyncDay,
    this.syncGeneration = 0,
    this.today,
    this.initialRoute = const TimeWallRoute.year(),
    this.onExit,
  });

  final int syncGeneration;
  final String? today;
  final List<DayRecord> days;
  final List<core.Anniversary> anniversaries;
  final core.Theme theme;
  final core.CardState defaultCardState;
  final bool initialStatsExpanded;
  final VoidCallback? onOpenSettings;
  final LingClient? client;

  /// 聊天记录设为不可见时，日详情只保留日期、天气、分数与互动统计（需求 12.4）。
  final bool contentHidden;

  /// 收藏、总结、小本本、高光标记变化后回写。返回更新后的日期，时间墙立即替换本地副本。
  final ValueChanged<DayRecord>? onDayChanged;
  final Future<void> Function(String date)? onSyncDay;
  final TimeWallRoute initialRoute;
  final VoidCallback? onExit;

  @override
  State<TimeWall> createState() => TimeWallState();
}

class TimeWallState extends State<TimeWall> {
  String _monthContext = '';
  late final _overlay = DesignOverlay(() {
    if (mounted) setState(() {});
  });
  static const _aggregator = TimeWallAggregator();

  late List<TimeWallRoute> _stack;
  final Map<String, DayRecord> _overrides = {};
  WeekFocus? _weekFocus;
  final Map<String, ScrollController> _scrollers = {};

  /// 月视图的卡片状态按「年-月」保存，离开该月后丢弃（需求 4.6）。
  final Map<String, MonthCardStates> _cardStates = {};
  bool _descending = true;

  @override
  void initState() {
    super.initState();
    _stack = [widget.initialRoute];
    SharedPreferences.getInstance()
        .then((prefs) {
          if (mounted)
            setState(
              () => _descending = prefs.getBool('timewall.descending') ?? true,
            );
        })
        .catchError((Object _) {});
  }

  @override
  void didUpdateWidget(covariant TimeWall oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncGeneration != widget.syncGeneration) _overrides.clear();
  }

  @override
  void dispose() {
    for (final controller in _scrollers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TimeWallRoute get _top => _stack.last;

  void _push(TimeWallRoute route) => setState(() => _stack.add(route));

  void _pop() {
    if (_stack.length == 1) {
      widget.onExit?.call();
      return;
    }
    final leaving = _stack.last;
    setState(() {
      _stack.removeLast();
      if (leaving.level == TimeWallLevel.month) {
        _cardStates.remove('${leaving.year}-${leaving.month}');
      }
    });
  }

  /// 月视图点年月文字回到月份选择页。
  /// 直接以月视图为入口时栈里没有选择页，补上一层；从选择页返回时回到月视图。
  void _openMonthPicker(int year, int month) {
    _cardStates.remove('$year-$month');
    setState(() {
      if (_stack.length >= 2 &&
          _stack[_stack.length - 2].level == TimeWallLevel.monthPicker) {
        _stack.removeLast();
      } else {
        _stack.add(TimeWallRoute.monthPicker(year));
      }
    });
  }

  ScrollController _scroller(String key) =>
      _scrollers.putIfAbsent(key, ScrollController.new);

  MonthCardStates _states(int year, int month) => _cardStates.putIfAbsent(
    '$year-$month',
    () => MonthCardStates(widget.defaultCardState),
  );

  @override
  Widget build(BuildContext context) {
    final useSystemBack =
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        _stack.length > 1;
    return Theme(
      data: lingThemeData(widget.theme),
      child: PopScope(
        canPop: !useSystemBack,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && useSystemBack) _pop();
        },
        child: Scaffold(
          key: ValueKey('timewall-${_top.level.name}'),
          body: SafeArea(child: _page()),
        ),
      ),
    );
  }

  Widget _page() {
    final route = _top;
    if (useDesignSurface) {
      if (route.level == TimeWallLevel.year) {
        return DesignSurface(
          theme: widget.theme,
          page: designYears(
            _aggregator.years(_days),
            (year) => _push(TimeWallRoute.monthPicker(year)),
            widget.onOpenSettings,
          ),
        );
      }
      if (route.level == TimeWallLevel.monthPicker) {
        final year = route.year!;
        return DesignSurface(
          theme: widget.theme,
          page: designMonths(
            year,
            _aggregator.monthsOf(year, _days),
            (month) => _push(TimeWallRoute.month(year, month)),
            _pop,
          ),
        );
      }
    }
    return switch (route.level) {
      TimeWallLevel.year => YearView(
        years: _aggregator.years(_days),
        onOpenYear: (year) => _push(TimeWallRoute.monthPicker(year)),
        onOpenSettings: widget.onOpenSettings ?? () {},
      ),
      TimeWallLevel.monthPicker => _monthPicker(route.year!),
      TimeWallLevel.month => _month(route.year!, route.month!),
      TimeWallLevel.day => _day(route.date!),
    };
  }

  Widget _monthPicker(int year) {
    final years = _aggregator.years(_days).map((item) => item.year).toList()
      ..sort();
    final index = years.indexOf(year);
    void selectYear(int selected) => setState(() {
      _stack[_stack.length - 1] = TimeWallRoute.monthPicker(selected);
    });
    return MonthPickerPage(
      year: year,
      months: _aggregator.monthsOf(year, _days),
      today: DateTime.now(),
      onPreviousYear: index > 0 ? () => selectYear(years[index - 1]) : null,
      onNextYear: index >= 0 && index < years.length - 1
          ? () => selectYear(years[index + 1])
          : null,
      onOpenMonth: (month) => _push(TimeWallRoute.month(year, month)),
      onBack: _pop,
    );
  }

  List<DayRecord> get _days => [
    for (final day in widget.days) _overrides[day.date] ?? day,
  ];

  DayRecord? _recordOf(String date) {
    final override = _overrides[date];
    if (override != null) return override;
    for (final day in widget.days) {
      if (day.date == date) return day;
    }
    if (date == _localToday)
      return DayRecord(date: date, synced: true, messageCount: 0);
    return null;
  }

  String get _localToday => DateTime.now().toIso8601String().substring(0, 10);

  void _commit(DayRecord day) {
    setState(() => _overrides[day.date] = day);
    widget.onDayChanged?.call(day);
  }

  Widget _day(String date) {
    final record = _recordOf(date);
    final client = widget.client;
    if (date == _localToday && record != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text('$date · 今天'),
          leading: IconButton(
            onPressed: _pop,
            icon: const Icon(Icons.arrow_back),
            tooltip: '返回月视图',
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              '今天还在进行中',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Text(
              widget.contentHidden
                  ? '内容已隐藏'
                  : (record.note?.trim().isNotEmpty == true
                        ? record.note!
                        : '还没有小本本'),
            ),
            const SizedBox(height: 16),
            if (!widget.contentHidden)
              OutlinedButton.icon(
                onPressed: () => _editNote(record),
                icon: const Icon(Icons.edit_note),
                label: Text(record.hasNote ? '编辑小本本' : '添加小本本'),
              ),
            OutlinedButton.icon(
              onPressed: () =>
                  _commit(record.copyWith(favorite: !record.favorite)),
              icon: Icon(
                record.favorite ? Icons.bookmark : Icons.bookmark_border,
              ),
              label: Text(record.favorite ? '取消收藏' : '收藏这一天'),
            ),
          ],
        ),
      );
    }
    if (record == null || client == null) {
      return _DayPlaceholder(date: date, onBack: _pop);
    }
    return DayDetailScreen(
      key: ValueKey(date),
      record: record,
      client: client,
      onBack: _pop,
      contentHidden: widget.contentHidden,
      initialStatsExpanded: widget.initialStatsExpanded,
      formContext: _monthContext,
      onChanged: _commit,
      onSyncDay: widget.onSyncDay,
      today: widget.today,
    );
  }

  void openDate(String date) {
    final year = int.parse(date.substring(0, 4));
    final month = int.parse(date.substring(5, 7));
    setState(
      () => _stack = [
        const TimeWallRoute.year(),
        TimeWallRoute.month(year, month),
        TimeWallRoute.day(date),
      ],
    );
  }

  void openMonth(String firstOfMonth) {
    final year = int.parse(firstOfMonth.substring(0, 4));
    final month = int.parse(firstOfMonth.substring(5, 7));
    setState(
      () => _stack = [
        const TimeWallRoute.year(),
        TimeWallRoute.month(year, month),
      ],
    );
  }

  void openWeek(String monday) {
    final start = DateTime.parse(monday);
    final dates = <String>{};
    for (var offset = 0; offset < 7; offset++) {
      final day = start.add(Duration(days: offset));
      dates.add(
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}',
      );
    }
    final days = [
      for (final day in _days)
        if (dates.contains(day.date) && day.countsInAggregate) day,
    ];
    final scores = [for (final day in days) day.weatherScore()]
        .whereType<int>()
        .toList();
    final overalls = [for (final day in days) day.overallScore]
        .whereType<int>()
        .toList();
    final period = core.WeatherService.periodWeather(scores);
    setState(() {
      _weekFocus = WeekFocus(
        label:
            '${start.year} 年第 ${((start.difference(DateTime(start.year)).inDays) / 7).ceil()} 周',
        dates: dates,
        weather: period.weather,
        averageOverall: overalls.isEmpty
            ? null
            : (overalls.reduce((a, b) => a + b) / overalls.length).round(),
      );
      _stack = [
        const TimeWallRoute.year(),
        TimeWallRoute.month(start.year, start.month),
      ];
    });
  }

  Widget _month(int year, int month) {
    final days = _aggregator.daysOf(year, month, _days);
    final today = DateTime.now();
    final todayKey = _localToday;
    if (year == today.year &&
        month == today.month &&
        !days.any((day) => day.date == todayKey)) {
      days.add(
        _overrides[todayKey] ??
            DayRecord(date: todayKey, synced: true, messageCount: 0),
      );
      days.sort((a, b) => a.date.compareTo(b.date));
    }
    final states = _states(year, month);
    void toggle(DayRecord day) => setState(() => states.toggle(day.date));
    void open(DayRecord day) => _push(TimeWallRoute.day(day.date));
    void clearWeek() => setState(() => _weekFocus = null);
    if (useDesignSurface) {
      final page = designMonth(
        year: year,
        month: month,
        days: days,
        summary: _aggregator.summarize(days),
        states: states,
        hidden: widget.contentHidden,
        previous: () => _shiftMonth(year, month, -1),
        next: () => _shiftMonth(year, month, 1),
        selectMonth: () => _openMonthPicker(year, month),
        toggle: toggle,
        open: open,
        actions: _openActions,
        focus: _weekFocus,
        showMonth: clearWeek,
      );
      _overlay.attach(page);
      _monthContext = page.html;
      return DesignSurface(theme: widget.theme, page: page);
    }
    return MonthView(
      year: year,
      month: month,
      days: days,
      anniversaries: widget.anniversaries,
      today: today,
      descending: _descending,
      onOrderChanged: (value) {
        setState(() => _descending = value);
        SharedPreferences.getInstance().then(
          (prefs) => prefs.setBool('timewall.descending', value),
        );
      },
      summary: _aggregator.summarize(days),
      states: states,
      scrollController: _scroller('month-$year-$month'),
      contentHidden: widget.contentHidden,
      onPreviousMonth: () => _shiftMonth(year, month, -1),
      onNextMonth: () => _shiftMonth(year, month, 1),
      onOpenMonthPicker: () => _openMonthPicker(year, month),
      onToggle: toggle,
      onOpenDay: open,
      onLongPress: (day) => _openActions(day),
      weekFocus: _weekFocus,
      onShowWholeMonth: clearWeek,
    );
  }

  void _shiftMonth(int year, int month, int delta) {
    final index = year * 12 + (month - 1) + delta;
    _cardStates.remove('$year-$month');
    setState(() {
      _weekFocus = null;
      _stack
        ..removeLast()
        ..add(TimeWallRoute.month(index ~/ 12, index % 12 + 1));
    });
  }

  Future<void> _openActions(DayRecord day) async {
    final current = _recordOf(day.date) ?? day;
    final isToday = current.date == _localToday;
    if (useDesignSurface) {
      final action = await _overlay.show<String>(
        (page, close) => designActionPanel(
          page,
          title: current.date,
          subtitle: '总分 ${scoreText(current.overallScore)}',
          anchor: 'day-${current.date}',
          wide: MediaQuery.sizeOf(context).width >= 768,
          close: close,
          items: [
            (
              value: 'favorite',
              label: current.favorite ? '取消收藏' : '收藏这一天',
              icon: 'mark',
              detail: null,
              danger: false,
            ),
            if (!widget.contentHidden && !isToday) ...[
              (
                value: 'summary',
                label: '编辑一句话总结',
                icon: 'edit',
                detail: '上限 120 字',
                danger: false,
              ),
              (
                value: 'note',
                label: current.hasNote ? '编辑小本本' : '添加小本本',
                icon: 'note',
                detail: '上限 200 字',
                danger: false,
              ),
            ] else if (!widget.contentHidden)
              (
                value: 'note',
                label: current.hasNote ? '编辑小本本' : '添加小本本',
                icon: 'note',
                detail: '上限 200 字',
                danger: false,
              ),
          ],
        ),
      );
      if (!mounted) return;
      switch (action) {
        case 'favorite':
          _commit(current.copyWith(favorite: !current.favorite));
        case 'summary':
          await _editSummary(current);
        case 'note':
          await _editNote(current);
        default:
          break;
      }
      return;
    }
    return LingSheetHost.show<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          key: const ValueKey('day-card-actions'),
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('action-favorite'),
              title: Text(current.favorite ? '取消收藏' : '收藏'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _commit(current.copyWith(favorite: !current.favorite));
              },
            ),
            if (!widget.contentHidden && !isToday) ...[
              ListTile(
                key: const ValueKey('action-summary'),
                title: const Text('编辑总结'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _editSummary(current);
                },
              ),
              ListTile(
                key: const ValueKey('action-note'),
                title: Text(
                  (current.note ?? '').trim().isEmpty ? '添加小本本' : '编辑小本本',
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _editNote(current);
                },
              ),
            ] else if (!widget.contentHidden)
              ListTile(
                key: const ValueKey('action-note'),
                title: Text(current.hasNote ? '编辑小本本' : '添加小本本'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _editNote(current);
                },
              ),
            if (isToday) ...[
              const ListTile(
                key: ValueKey('action-summary'),
                title: Text('编辑总结'),
                onTap: null,
              ),
              const ListTile(
                key: ValueKey('action-reevaluate'),
                title: Text('重新评估'),
                onTap: null,
              ),
              const ListTile(title: Text('互动统计'), onTap: null),
              const ListTile(title: Text('对话流'), onTap: null),
            ],
            ListTile(
              key: const ValueKey('action-cancel'),
              title: const Text('取消'),
              onTap: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editSummary(DayRecord day) async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => TextEditPage(
          title: '编辑总结',
          subtitle: day.date,
          formContext: _monthContext,
          initial: day.userSummary ?? day.aiSummary ?? '',
          limit: 120,
          limitHint: '总结不超过 120 字',
          abandonPrompt: '总结尚未保存，确认放弃修改？',
          restoreText: (day.aiSummary ?? '').length > 120
              ? day.aiSummary!.substring(0, 120)
              : (day.aiSummary ?? ''),
        ),
      ),
    );
    if (saved == null) return;
    final ai = (day.aiSummary ?? '').trim();
    _commit(
      day.copyWith(
        userSummary: saved,
        clearUserSummary: saved.trim().isEmpty || saved.trim() == ai,
      ),
    );
  }

  Future<void> _editNote(DayRecord day) async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => TextEditPage(
          title: (day.note ?? '').trim().isEmpty ? '添加小本本' : '编辑小本本',
          subtitle: day.date,
          formContext: _monthContext,
          initial: day.note ?? '',
          limit: 200,
          limitHint: '小本本不超过 200 字',
          abandonPrompt: '小本本尚未保存，确认放弃修改？',
        ),
      ),
    );
    if (saved == null) return;
    _commit(
      saved.trim().isEmpty
          ? day.copyWith(clearNote: true)
          : day.copyWith(note: saved.trim()),
    );
  }
}

class _DayPlaceholder extends StatelessWidget {
  const _DayPlaceholder({required this.date, required this.onBack});

  final String date;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: ValueKey('day-detail-$date'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          key: const ValueKey('back'),
          tooltip: '返回',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(date, key: const ValueKey('day-detail-date')),
        ),
      ],
    );
  }
}
