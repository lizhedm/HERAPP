import 'package:ling_core/ling_core.dart' as core;
import 'package:lunar/lunar.dart' as lunar;

import '../timewall/time_wall_data.dart';

class TimelineAnniversary {
  const TimelineAnniversary(this.item, this.daysFromToday);
  final core.Anniversary item;
  final int daysFromToday;
}

class TimelineGroup {
  const TimelineGroup(this.date, this.note, this.anniversaries);
  final String date;
  final DayRecord? note;
  final List<TimelineAnniversary> anniversaries;
}

class TimelineService {
  const TimelineService();

  List<TimelineGroup> build({
    required List<DayRecord> days,
    required List<core.Anniversary> anniversaries,
    required DateTime today,
  }) {
    final groups = <String, _TimelineBuilder>{};
    for (final day in days) {
      if ((day.note ?? '').trim().isEmpty) continue;
      (groups[day.date] ??= _TimelineBuilder()).note = day;
    }

    const recurrence = core.AnniversaryService();
    final todayDate = DateTime(today.year, today.month, today.day);
    final windowEnd = todayDate.add(const Duration(days: 90));
    for (final item in anniversaries) {
      if (item.deleted) continue;
      final next = recurrence.nextOnOrAfter(item, todayDate);
      final occurrence = next != null && !next.isAfter(windowEnd)
          ? next
          : !DateTime.parse(item.targetDate).isAfter(todayDate)
          ? recurrence.previousOnOrBefore(item, todayDate)
          : null;
      if (occurrence == null) continue;
      final date = occurrence.toIso8601String().substring(0, 10);
      final offset = DateTime.utc(
        occurrence.year,
        occurrence.month,
        occurrence.day,
      ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
      (groups[date] ??= _TimelineBuilder()).anniversaries.add(
        TimelineAnniversary(item, offset),
      );
    }

    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final date in dates)
        TimelineGroup(
          date,
          groups[date]!.note,
          groups[date]!.anniversaries
            ..sort((a, b) => a.item.createdAt.compareTo(b.item.createdAt)),
        ),
    ];
  }
}

class _TimelineBuilder {
  DayRecord? note;
  final List<TimelineAnniversary> anniversaries = [];
}

class AnniversaryCalendar {
  static DateTime toSolar(int year, int month, int day) {
    final lunarMonth = lunar.LunarMonth.fromYm(year, month);
    if (lunarMonth == null || day < 1 || day > lunarMonth.getDayCount()) {
      throw const FormatException('无效的农历日期');
    }
    final solar = lunar.Lunar.fromYmd(year, month, day).getSolar();
    return DateTime(solar.getYear(), solar.getMonth(), solar.getDay());
  }

  static ({int year, int month, int day}) fromSolar(DateTime date) {
    final result = lunar.Lunar.fromDate(date);
    return (
      year: result.getYear(),
      month: result.getMonth(),
      day: result.getDay(),
    );
  }
}
