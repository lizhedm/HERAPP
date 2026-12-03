import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:lunar/lunar.dart' as lunar;

import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';
import 'anniversary_data.dart';
import 'timeline_page.dart';

class AnniversaryManagePage extends StatefulWidget {
  const AnniversaryManagePage({
    super.key,
    required this.anniversaries,
    required this.today,
    this.onSave,
    this.onDelete,
  });
  final List<core.Anniversary> anniversaries;
  final DateTime today;
  final Future<core.Anniversary> Function(core.Anniversary)? onSave;
  final Future<void> Function(core.Anniversary)? onDelete;

  @override
  State<AnniversaryManagePage> createState() => _AnniversaryManagePageState();
}

class _AnniversaryManagePageState extends State<AnniversaryManagePage> {
  late final List<core.Anniversary> _items = [...widget.anniversaries];
  String _query = '';

  Future<core.Anniversary> _save(core.Anniversary item) async {
    final saved = await widget.onSave?.call(item) ?? item;
    setState(() {
      _items.removeWhere((old) => old.id == saved.id);
      _items.add(saved);
    });
    return saved;
  }

  Future<void> _delete(core.Anniversary item) async {
    await widget.onDelete?.call(item);
    setState(() => _items.removeWhere((old) => old.id == item.id));
  }

  Future<void> _edit([core.Anniversary? item]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AnniversaryEditor(
        item: item,
        today: widget.today,
        onSave: _save,
        onDelete: _delete,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final shown =
        _items.where((item) => item.name.contains(_query.trim())).toList()
          ..sort(
            (a, b) => const core.AnniversaryService()
                .targetSolarDate(b)
                .compareTo(const core.AnniversaryService().targetSolarDate(a)),
          );
    return LingWallpaper(
      child: Scaffold(
        backgroundColor: palette.pageBackground,
        appBar: AppBar(
          title: const Text('纪念日管理'),
          backgroundColor: palette.pageBackground,
        ),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextField(
              key: const ValueKey('anniversary-manage-search'),
              decoration: const InputDecoration(
                hintText: '搜索纪念日名称',
                prefixIcon: Icon(Icons.search),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(5)),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('新增纪念日'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '全部纪念日 · 按目标日倒序 · ${shown.length}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            for (final item in shown)
              Card(
                key: ValueKey('anniversary-manage-row-${item.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                  side: BorderSide(color: Theme.of(context).dividerColor),
                ),
                child: ListTile(
                  title: Text(item.name),
                  subtitle: Text(
                    '${item.targetDate}${item.calendar == core.CalendarSystem.LUNAR
                        ? item.lunarLeapMonth
                              ? '（农历闰月）'
                              : '（农历）'
                        : ''} · ${anniversaryRepeat(item)} · ${_delta(item)}',
                  ),
                  onTap: () => _edit(item),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: '编辑纪念日',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _edit(item),
                      ),
                      IconButton(
                        tooltip: '删除',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _confirmDelete(item),
                      ),
                    ],
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('改动会同步到时间线与时间墙标签。删除不会影响小本本和其他纪念日。'),
            ),
          ],
        ),
      ),
    );
  }

  String _delta(core.Anniversary item) {
    const service = core.AnniversaryService();
    final next = service.nextOnOrAfter(item, widget.today);
    final occurrence = next ?? service.previousOnOrBefore(item, widget.today);
    if (occurrence == null) return '';
    final days = DateTime.utc(occurrence.year, occurrence.month, occurrence.day)
        .difference(
          DateTime.utc(widget.today.year, widget.today.month, widget.today.day),
        )
        .inDays;
    return anniversaryDelta(days);
  }

  Future<void> _confirmDelete(core.Anniversary item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除纪念日？'),
        content: Text('删除“${item.name}”后，时间线与时间墙标签将同步移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _delete(item);
  }
}

class AnniversaryEditor extends StatefulWidget {
  const AnniversaryEditor({
    super.key,
    this.item,
    required this.today,
    this.onSave,
    this.onDelete,
  });
  final core.Anniversary? item;
  final DateTime today;
  final Future<core.Anniversary> Function(core.Anniversary)? onSave;
  final Future<void> Function(core.Anniversary)? onDelete;

  @override
  State<AnniversaryEditor> createState() => _AnniversaryEditorState();
}

class _AnniversaryEditorState extends State<AnniversaryEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item?.name ?? '',
  );
  late final TextEditingController _interval = TextEditingController(
    text: '${widget.item?.repeatInterval ?? 1}',
  );
  late String? _date = widget.item?.targetDate;
  late core.CalendarSystem _calendar =
      widget.item?.calendar ?? core.CalendarSystem.GREGORIAN;
  late bool _lunarLeapMonth = widget.item?.lunarLeapMonth ?? false;
  late core.AnniversaryRepeatUnit _repeat =
      widget.item?.repeatUnit ?? core.AnniversaryRepeatUnit.NONE;
  late final Set<int> _milestoneDays = {...?widget.item?.milestoneDays};
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _interval.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final result =
        await showDialog<
          ({String date, core.CalendarSystem calendar, bool lunarLeapMonth})
        >(
          context: context,
          builder: (_) => AnniversaryDatePicker(
            initial: _date == null || _calendar == core.CalendarSystem.LUNAR
                ? widget.today
                : DateTime.parse(_date!),
            calendar: _calendar,
            initialLunarDate: _calendar == core.CalendarSystem.LUNAR
                ? _date
                : null,
            initialLeapMonth: _lunarLeapMonth,
          ),
        );
    if (result != null) {
      setState(() {
        _date = result.date;
        _calendar = result.calendar;
        _lunarLeapMonth = result.lunarLeapMonth;
      });
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final interval = int.tryParse(_interval.text);
    if (name.isEmpty ||
        name.runes.length > 20 ||
        _date == null ||
        (_repeat != core.AnniversaryRepeatUnit.NONE &&
            (interval == null || interval < 1))) {
      setState(() => _error = '请填写 1-20 字名称、目标日和有效的重复间隔');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final source = widget.item;
    final item = core.Anniversary(
      id: source?.id ?? '',
      name: name,
      targetDate: _date!,
      calendar: _calendar,
      lunarLeapMonth: _lunarLeapMonth,
      repeatUnit: _repeat,
      repeatInterval: _repeat == core.AnniversaryRepeatUnit.NONE
          ? 1
          : interval!,
      milestoneDays: [
        for (final days in core.anniversaryMilestoneOptions)
          if (_milestoneDays.contains(days)) days,
      ],
      createdAt: source?.createdAt ?? 0,
      updatedAt: source?.updatedAt ?? 0,
    );
    try {
      await widget.onSave?.call(item);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _error = '保存失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final item = widget.item;
    if (item == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除纪念日？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.onDelete?.call(item);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final date = _date;
    final selected = date == null
        ? null
        : core.Anniversary(
            id: '',
            name: _name.text,
            targetDate: date,
            calendar: _calendar,
            lunarLeapMonth: _lunarLeapMonth,
            repeatUnit: _repeat,
            repeatInterval: (int.tryParse(_interval.text) ?? 1).clamp(
              1,
              999999,
            ),
            milestoneDays: [
              for (final days in core.anniversaryMilestoneOptions)
                if (_milestoneDays.contains(days)) days,
            ],
          );
    final service = const core.AnniversaryService();
    final occurrence = selected == null
        ? null
        : service.nextOnOrAfter(selected, widget.today) ??
              service.previousOnOrBefore(selected, widget.today);
    final days = occurrence == null
        ? null
        : DateTime.utc(occurrence.year, occurrence.month, occurrence.day)
              .difference(
                DateTime.utc(
                  widget.today.year,
                  widget.today.month,
                  widget.today.day,
                ),
              )
              .inDays;
    return LingWallpaper(
      child: Scaffold(
        backgroundColor: palette.pageBackground,
        appBar: AppBar(
          title: Text(widget.item == null ? '新增纪念日' : '编辑纪念日'),
          backgroundColor: palette.pageBackground,
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            decoration: BoxDecoration(
              color: palette.navBackground,
              border: Border(top: BorderSide(color: palette.outline)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        child: Text(_saving ? '保存中…' : '保存'),
                      ),
                    ),
                  ],
                ),
                if (widget.item != null)
                  TextButton(onPressed: _delete, child: const Text('删除纪念日')),
              ],
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text('事件名称 *'),
            TextField(
              controller: _name,
              maxLength: 20,
              decoration: const InputDecoration(
                hintText: '输入纪念日名称',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(5)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('目标日 *'),
            OutlinedButton(
              onPressed: _pickDate,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      date == null
                          ? '选择日期'
                          : '$date（${_calendar == core.CalendarSystem.LUNAR
                                ? _lunarLeapMonth
                                      ? '农历闰月'
                                      : '农历'
                                : '公历'}）',
                    ),
                  ),
                  const Icon(Icons.calendar_month_outlined, size: 18),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text('重复设置'),
            LingSegmented<core.AnniversaryRepeatUnit>(
              key: const ValueKey('anniversary-repeat-options'),
              values: core.AnniversaryRepeatUnit.values,
              labels: const ['不重复', '每周', '每月', '每年'],
              selected: _repeat,
              onChanged: (unit) => setState(() => _repeat = unit),
            ),
            if (_repeat != core.AnniversaryRepeatUnit.NONE) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _interval,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  isDense: true,
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(5)),
                  ),
                  labelText:
                      '每隔多少${switch (_repeat) {
                        core.AnniversaryRepeatUnit.WEEK => '周',
                        core.AnniversaryRepeatUnit.MONTH => '月',
                        _ => '年',
                      }}重复',
                ),
              ),
            ],
            const SizedBox(height: 12),
            ExpansionTile(
              title: const Text('固定天数纪念日'),
              subtitle: _milestoneDays.isEmpty
                  ? null
                  : Text('已选 ${_milestoneDays.length} 项'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final days in core.anniversaryMilestoneOptions)
                        FilterChip(
                          label: Text('$days天'),
                          selected: _milestoneDays.contains(days),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _milestoneDays.add(days);
                            } else {
                              _milestoneDays.remove(days);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Container(
              key: const ValueKey('anniversary-live-preview'),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                border: Border.all(color: palette.outlineVariant),
                borderRadius: BorderRadius.circular(palette.cardRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('实时预览', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Text(days == null ? '请选择目标日' : anniversaryDelta(days)),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AnniversaryDatePicker extends StatefulWidget {
  const AnniversaryDatePicker({
    super.key,
    required this.initial,
    required this.calendar,
    this.initialLunarDate,
    this.initialLeapMonth = false,
  });
  final DateTime initial;
  final core.CalendarSystem calendar;
  final String? initialLunarDate;
  final bool initialLeapMonth;
  @override
  State<AnniversaryDatePicker> createState() => _AnniversaryDatePickerState();
}

class _AnniversaryDatePickerState extends State<AnniversaryDatePicker> {
  static const _firstYear = 1900;
  static const _lastYear = 2100;
  late core.CalendarSystem _calendar = widget.calendar;
  late DateTime _solar = widget.initial;
  late int _year = widget.calendar == core.CalendarSystem.LUNAR
      ? widget.initialLunarDate == null
            ? AnniversaryCalendar.fromSolar(widget.initial).year
            : int.parse(widget.initialLunarDate!.split('-')[0])
      : widget.initial.year;
  late int _month = widget.calendar == core.CalendarSystem.LUNAR
      ? widget.initialLunarDate == null
            ? AnniversaryCalendar.fromSolar(widget.initial).month
            : int.parse(widget.initialLunarDate!.split('-')[1]) *
                  (widget.initialLeapMonth ? -1 : 1)
      : widget.initial.month;
  late int _day = widget.calendar == core.CalendarSystem.LUNAR
      ? widget.initialLunarDate == null
            ? AnniversaryCalendar.fromSolar(widget.initial).day
            : int.parse(widget.initialLunarDate!.split('-')[2])
      : widget.initial.day;

  void _switch(core.CalendarSystem next) => setState(() {
    if (next == _calendar) return;
    if (next == core.CalendarSystem.LUNAR) {
      final lunar = AnniversaryCalendar.fromSolar(
        DateTime(_year, _month, _day),
      );
      _year = lunar.year;
      _month = lunar.month;
      _day = lunar.day;
    } else {
      _solar = AnniversaryCalendar.toSolar(_year, _month, _day);
      _year = _solar.year;
      _month = _solar.month;
      _day = _solar.day;
    }
    _calendar = next;
  });

  void _shift(int delta) => setState(() {
    if (_calendar == core.CalendarSystem.LUNAR) {
      final months = lunar.LunarYear.fromYear(_year).getMonthsInYear();
      final index =
          months.indexWhere((value) => value.getMonth() == _month) + delta;
      if (index < 0) {
        _year--;
        _month = lunar.LunarYear.fromYear(_year)
            .getMonthsInYear()
            .last
            .getMonth();
      } else if (index >= months.length) {
        _year++;
        _month = lunar.LunarYear.fromYear(_year)
            .getMonthsInYear()
            .first
            .getMonth();
      } else {
        _month = months[index].getMonth();
      }
    } else {
      final next = DateTime(_year, _month + delta);
      _year = next.year;
      _month = next.month;
    }
    _day = 1;
  });

  Future<void> _chooseYear() async {
    final year = await _wheel(
      title: '选择年份',
      values: [for (var value = _firstYear; value <= _lastYear; value++) value],
      selected: _year,
      label: (value) => '$value',
    );
    if (year == null) return;
    setState(() {
      _year = year;
      if (_calendar == core.CalendarSystem.LUNAR &&
          !lunar.LunarYear.fromYear(year)
              .getMonthsInYear()
              .any((m) => m.getMonth() == _month)) {
        _month = _month.abs();
      }
      _clampDay();
    });
  }

  Future<void> _chooseMonth() async {
    final months = _calendar == core.CalendarSystem.LUNAR
        ? [
            for (final month in lunar.LunarYear.fromYear(
              _year,
            ).getMonthsInYear())
              month.getMonth(),
          ]
        : [for (var month = 1; month <= 12; month++) month];
    final month = await _wheel(
      title: '选择月份',
      values: months,
      selected: _month,
      label: (value) => value < 0 ? '闰${-value} 月' : '$value 月',
    );
    if (month == null) return;
    setState(() {
      _month = month;
      _clampDay();
    });
  }

  void _clampDay() {
    final count = _calendar == core.CalendarSystem.LUNAR
        ? _lunarCount()
        : DateTime(_year, _month + 1, 0).day;
    if (_day > count) _day = count;
  }

  Future<int?> _wheel({
    required String title,
    required List<int> values,
    required int selected,
    required String Function(int) label,
  }) async {
    var choice = values.indexOf(selected);
    if (choice < 0) choice = 0;
    final controller = FixedExtentScrollController(initialItem: choice);
    try {
      return await showModalBottomSheet<int>(
        context: context,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: 300,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('取消'),
                      ),
                      Expanded(child: Center(child: Text(title))),
                      TextButton(
                        onPressed: () => Navigator.pop(context, values[choice]),
                        child: const Text('完成'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: Container(
                          height: 40,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      ListWheelScrollView.useDelegate(
                        controller: controller,
                        itemExtent: 40,
                        physics: const FixedExtentScrollPhysics(),
                        onSelectedItemChanged: (index) => choice = index,
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: values.length,
                          builder: (_, index) =>
                              Center(child: Text(label(values[index]))),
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
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lunar = _calendar == core.CalendarSystem.LUNAR;
    final count = lunar ? _lunarCount() : DateTime(_year, _month + 1, 0).day;
    final first = lunar
        ? AnniversaryCalendar.toSolar(_year, _month, 1)
        : DateTime(_year, _month, 1);
    final lead = first.weekday - 1;
    return AlertDialog(
      title: const Text(
        '选择目标日',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(7),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      actionsPadding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<core.CalendarSystem>(
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                minimumSize: WidgetStatePropertyAll(Size(0, 30)),
                textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12)),
              ),
              segments: const [
                ButtonSegment(
                  value: core.CalendarSystem.GREGORIAN,
                  label: Text('公历'),
                ),
                ButtonSegment(
                  value: core.CalendarSystem.LUNAR,
                  label: Text('农历'),
                ),
              ],
              selected: {_calendar},
              onSelectionChanged: (selection) => _switch(selection.first),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                TextButton(
                  key: const ValueKey('anniversary-year'),
                  onPressed: _chooseYear,
                  child: Text('$_year 年'),
                ),
                TextButton(
                  key: const ValueKey('anniversary-month'),
                  onPressed: _chooseMonth,
                  child: Text('${_month < 0 ? '闰${-_month}' : _month} 月'),
                ),
                IconButton(
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 7,
              childAspectRatio: 1,
              children: [
                for (final name in ['一', '二', '三', '四', '五', '六', '日'])
                  Center(
                    child: Text(name, style: const TextStyle(fontSize: 11)),
                  ),
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (var day = 1; day <= count; day++)
                  InkWell(
                    onTap: () => setState(() => _day = day),
                    child: Center(
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: _day == day
                            ? Theme.of(context).colorScheme.primary
                            : Colors.transparent,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12,
                            color: _day == day ? Colors.white : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          onPressed: () {
            Navigator.pop(context, (
              date: AnniversaryCalendar.format(_year, _month, _day),
              calendar: _calendar,
              lunarLeapMonth: lunar && _month < 0,
            ));
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  int _lunarCount() {
    for (var day = 30; day >= 29; day--) {
      try {
        AnniversaryCalendar.toSolar(_year, _month, day);
        return day;
      } catch (_) {}
    }
    return 29;
  }
}
