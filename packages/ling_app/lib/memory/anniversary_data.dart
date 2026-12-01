import 'package:ling_core/ling_core.dart' as core;
import 'package:lunar/lunar.dart' as lunar;

import '../timewall/time_wall_data.dart';

class TimelineAnniversary {
  const TimelineAnniversary(
    this.item,
    this.daysFromToday, {
    this.milestoneDays,
  });
  final core.Anniversary item;
  final int daysFromToday;
  final int? milestoneDays;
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
    final windowEnd = DateTime(today.year, today.month, today.day + 90);
    for (final item in anniversaries) {
      if (item.deleted) continue;
      final upcoming = <DateTime>[];
      var nextRegular = recurrence.nextRegularOnOrAfter(item, todayDate);
      while (nextRegular != null && !nextRegular.isAfter(windowEnd)) {
        upcoming.add(nextRegular);
        final followingDay = DateTime(
          nextRegular.year,
          nextRegular.month,
          nextRegular.day + 1,
        );
        nextRegular = recurrence.nextRegularOnOrAfter(item, followingDay);
      }
      for (final days in item.milestoneDays) {
        final date = recurrence.milestoneDate(item, days);
        if (!date.isBefore(todayDate) && !date.isAfter(windowEnd)) {
          upcoming.add(date);
        }
      }
      final occurrences = upcoming.isNotEmpty
          ? upcoming
          : [recurrence.previousOnOrBefore(item, todayDate)];
      final target = recurrence.targetSolarDate(item);
      if (!target.isAfter(windowEnd)) occurrences.add(target);
      for (final occurrence in occurrences.whereType<DateTime>().toSet()) {
        final date = occurrence.toIso8601String().substring(0, 10);
        final offset = DateTime.utc(
          occurrence.year,
          occurrence.month,
          occurrence.day,
        ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
        (groups[date] ??= _TimelineBuilder()).anniversaries.add(
          TimelineAnniversary(
            item,
            offset,
            milestoneDays: recurrence.milestoneOn(item, occurrence),
          ),
        );
      }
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
  static String format(int year, int month, int day) =>
      '${year.toString().padLeft(4, '0')}-${month.abs().toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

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
