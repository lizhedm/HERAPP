import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../timewall/time_wall_data.dart';
import 'anniversary_data.dart';
import 'anniversary_editor.dart';

const anniversaryColors = <Color>[
  Color(0xffbd5266),
  Color(0xff277a72),
  Color(0xff8b6bba),
  Color(0xffb07827),
  Color(0xff4074aa),
  Color(0xffad6352),
];

Color anniversaryColor(core.Anniversary item, List<core.Anniversary> all) {
  final ordered = [...all]
    ..sort(
      (a, b) => a.createdAt != b.createdAt
          ? a.createdAt.compareTo(b.createdAt)
          : a.id.compareTo(b.id),
    );
  final index = ordered.indexWhere((candidate) => candidate.id == item.id);
  return anniversaryColors[(index < 0 ? 0 : index) % anniversaryColors.length];
}

String anniversaryDelta(int days) => days > 0
    ? '距离还有 $days 天'
    : days < 0
    ? '已过 ${-days} 天'
    : '就在今天';

String anniversaryRepeat(core.Anniversary item) => switch (item.repeatUnit) {
  core.AnniversaryRepeatUnit.NONE => '不重复',
  core.AnniversaryRepeatUnit.WEEK => '每 ${item.repeatInterval} 周',
  core.AnniversaryRepeatUnit.MONTH => '每 ${item.repeatInterval} 月',
  core.AnniversaryRepeatUnit.YEAR => '每 ${item.repeatInterval} 年',
};

String anniversaryDateLabel(core.Anniversary item) {
  if (item.calendar == core.CalendarSystem.GREGORIAN) return item.targetDate;
  final parts = item.targetDate.split('-');
  final month = int.parse(parts[1]);
  final day = int.parse(parts[2]);
  return '（对应农历${item.lunarLeapMonth ? '闰' : ''}$month月$day日）';
}

class TimelinePage extends StatelessWidget {
  const TimelinePage({
    super.key,
    required this.days,
    required this.anniversaries,
    required this.today,
    required this.contentHidden,
    this.onOpenDay,
    this.onSave,
    this.onDelete,
    this.scrollController,
  });

  final List<DayRecord> days;
  final List<core.Anniversary> anniversaries;
  final DateTime today;
  final bool contentHidden;
  final ValueChanged<DayRecord>? onOpenDay;
  final Future<core.Anniversary> Function(core.Anniversary)? onSave;
  final Future<void> Function(core.Anniversary)? onDelete;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final groups = const TimelineService().build(
      days: days,
      anniversaries: anniversaries,
      today: today,
    );
    final todayKey =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final timeline = [
      ...groups,
      if (groups.every((group) => group.date != todayKey))
        TimelineGroup(todayKey, null, const []),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 12, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AnniversaryManagePage(
                      anniversaries: anniversaries,
                      today: today,
                      onSave: onSave,
                      onDelete: onDelete,
                    ),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('管理纪念日'),
                    Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: const PageStorageKey('timeline-list'),
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(24, 4, 18, 24),
            itemCount: timeline.length + (groups.isEmpty ? 1 : 0),
            itemBuilder: (context, index) => index == timeline.length
                ? Center(
                    child: Column(
                      children: [
                        const Icon(Icons.event_note_outlined, size: 42),
                        const SizedBox(height: 12),
                        const Text('这段时间没有即将到来的纪念日'),
                        const SizedBox(height: 5),
                        const Text('未来90天没有纪念日或还未添加小本本'),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => AnniversaryEditor(
                                today: today,
                                onSave: onSave,
                                onDelete: onDelete,
                              ),
                            ),
                          ),
                          child: const Text('去添加纪念日'),
                        ),
                      ],
                    ),
                  )
                : _group(context, timeline[index]),
          ),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, TimelineGroup group) {
    final isToday =
        group.date ==
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    return Container(
      key: ValueKey(isToday ? 'timeline-today' : 'timeline-${group.date}'),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Color(0xffd9d4cc), width: 2)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 0, 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -24,
            top: 4,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: group.note == null && group.anniversaries.isNotEmpty
                    ? anniversaryColor(
                        group.anniversaries.first.item,
                        anniversaries,
                      )
                    : const Color(0xff777b83),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isToday ? '今天' : group.date,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              if (isToday)
                Text(group.date, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 7),
              for (final occurrence in group.anniversaries)
                _entry(
                  context,
                  anniversaryColor(occurrence.item, anniversaries),
                  '纪念日',
                  occurrence.milestoneDays == null
                      ? occurrence.item.name
                      : '${occurrence.item.name} · ${occurrence.milestoneDays}天',
                  '${anniversaryDelta(occurrence.daysFromToday)} · ${anniversaryDateLabel(occurrence.item)}',
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AnniversaryEditor(
                        item: occurrence.item,
                        today: today,
                        onSave: onSave,
                        onDelete: onDelete,
                      ),
                    ),
                  ),
                ),
              if (group.note != null) _noteEntry(context, group.note!),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entry(
    BuildContext context,
    Color color,
    String tag,
    String title,
    String? subtitle,
    VoidCallback onTap,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                color: color.withValues(alpha: .13),
                child: Text(tag, style: TextStyle(color: color, fontSize: 11)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 17),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _noteEntry(BuildContext context, DayRecord note) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
      child: InkWell(
        onTap: () => onOpenDay?.call(note),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                color: const Color(0xff69727c).withValues(alpha: .12),
                child: const Text(
                  '小本本',
                  style: TextStyle(fontSize: 11, color: Color(0xff69727c)),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                contentHidden ? '内容已隐藏' : note.note!.trim(),
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
