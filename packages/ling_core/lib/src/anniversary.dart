import 'enums.dart';
import 'package:lunar/lunar.dart' as lunar;

const anniversaryMilestoneOptions = [100, 200, 300, 520, 1000, 1314];

class Anniversary {
  const Anniversary({
    required this.id,
    required this.name,
    required this.targetDate,
    this.calendar = CalendarSystem.GREGORIAN,
    this.repeatUnit = AnniversaryRepeatUnit.NONE,
    this.repeatInterval = 1,
    this.createdAt = 0,
    this.updatedAt = 0,
    this.deleted = false,
    this.lunarLeapMonth = false,
    this.milestoneDays = const [],
  }) : assert(repeatInterval > 0);

  final String id;
  final String name;
  final String targetDate;
  final CalendarSystem calendar;
  final AnniversaryRepeatUnit repeatUnit;
  final int repeatInterval;
  final int createdAt;
  final int updatedAt;
  final bool deleted;
  final bool lunarLeapMonth;
  final List<int> milestoneDays;
}

class AnniversaryService {
  const AnniversaryService();

  DateTime targetSolarDate(Anniversary item) {
    if (item.calendar == CalendarSystem.GREGORIAN) {
      return DateTime.parse(item.targetDate);
    }
    final parts = item.targetDate.split('-').map(int.parse).toList();
    if (parts.length != 3) throw const FormatException('Invalid lunar date');
    return _lunarDate(
        parts[0], item.lunarLeapMonth ? -parts[1] : parts[1], parts[2]);
  }

  DateTime milestoneDate(Anniversary item, int days) {
    final target = targetSolarDate(item);
    final result = DateTime.utc(target.year, target.month, target.day)
        .add(Duration(days: days));
    return DateTime(result.year, result.month, result.day);
  }

  int? milestoneOn(Anniversary item, DateTime date) {
    for (final days in item.milestoneDays) {
      if (milestoneDate(item, days) ==
          DateTime(date.year, date.month, date.day)) {
        return days;
      }
    }
    return null;
  }

  bool occursOn(Anniversary item, DateTime date) =>
      nextOnOrAfter(item, date) == DateTime(date.year, date.month, date.day);

  DateTime? nextOnOrAfter(Anniversary item, DateTime date) {
    final regular = nextRegularOnOrAfter(item, date);
    DateTime? next = regular;
    final from = DateTime(date.year, date.month, date.day);
    if (item.deleted) return null;
    for (final days in item.milestoneDays) {
      final candidate = milestoneDate(item, days);
      if (!candidate.isBefore(from) &&
          (next == null || candidate.isBefore(next))) {
        next = candidate;
      }
    }
    return next;
  }

  DateTime? nextRegularOnOrAfter(Anniversary item, DateTime date) {
    if (item.deleted) return null;
    final target = targetSolarDate(item);
    final from = DateTime(date.year, date.month, date.day);
    if (!target.isBefore(from)) return target;
    if (item.calendar == CalendarSystem.LUNAR &&
        (item.repeatUnit == AnniversaryRepeatUnit.MONTH ||
            item.repeatUnit == AnniversaryRepeatUnit.YEAR)) {
      return _lunarRepeat(item, from, forward: true);
    }
    switch (item.repeatUnit) {
      case AnniversaryRepeatUnit.NONE:
        return null;
      case AnniversaryRepeatUnit.WEEK:
        final step = item.repeatInterval * 7;
        final cycles = (from.difference(target).inDays + step - 1) ~/ step;
        return target.add(Duration(days: cycles * step));
      case AnniversaryRepeatUnit.MONTH:
      case AnniversaryRepeatUnit.YEAR:
        final step = item.repeatInterval *
            (item.repeatUnit == AnniversaryRepeatUnit.YEAR ? 12 : 1);
        var cycles =
            ((from.year - target.year) * 12 + from.month - target.month) ~/
                step;
        var candidate = _monthOccurrence(target, cycles * step);
        if (candidate.isBefore(from))
          candidate = _monthOccurrence(target, ++cycles * step);
        return candidate;
    }
  }

  DateTime? previousOnOrBefore(Anniversary item, DateTime date) {
    final regular = previousRegularOnOrBefore(item, date);
    DateTime? previous = regular;
    final through = DateTime(date.year, date.month, date.day);
    if (item.deleted) return null;
    for (final days in item.milestoneDays) {
      final candidate = milestoneDate(item, days);
      if (!candidate.isAfter(through) &&
          (previous == null || candidate.isAfter(previous))) {
        previous = candidate;
      }
    }
    return previous;
  }

  DateTime? previousRegularOnOrBefore(Anniversary item, DateTime date) {
    if (item.deleted) return null;
    final target = targetSolarDate(item);
    final through = DateTime(date.year, date.month, date.day);
    if (target.isAfter(through)) return null;
    if (item.calendar == CalendarSystem.LUNAR &&
        (item.repeatUnit == AnniversaryRepeatUnit.MONTH ||
            item.repeatUnit == AnniversaryRepeatUnit.YEAR)) {
      return _lunarRepeat(item, through, forward: false);
    }
    switch (item.repeatUnit) {
      case AnniversaryRepeatUnit.NONE:
        return target;
      case AnniversaryRepeatUnit.WEEK:
        final step = item.repeatInterval * 7;
        final cycles = through.difference(target).inDays ~/ step;
        return target.add(Duration(days: cycles * step));
      case AnniversaryRepeatUnit.MONTH:
      case AnniversaryRepeatUnit.YEAR:
        final step = item.repeatInterval *
            (item.repeatUnit == AnniversaryRepeatUnit.YEAR ? 12 : 1);
        var cycles = ((through.year - target.year) * 12 +
                through.month -
                target.month) ~/
            step;
        var candidate = _monthOccurrence(target, cycles * step);
        if (candidate.isAfter(through))
          candidate = _monthOccurrence(target, --cycles * step);
        return candidate;
    }
  }

  DateTime _monthOccurrence(DateTime anchor, int months) {
    final first = DateTime(anchor.year, anchor.month + months);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(
        first.year, first.month, anchor.day < lastDay ? anchor.day : lastDay);
  }

  DateTime? _lunarRepeat(Anniversary item, DateTime boundary,
      {required bool forward}) {
    final parts = item.targetDate.split('-').map(int.parse).toList();
    final year = parts[0];
    final month = item.lunarLeapMonth ? -parts[1] : parts[1];
    final day = parts[2];
    if (item.repeatUnit == AnniversaryRepeatUnit.YEAR) {
      DateTime? previous;
      for (var current = year;
          current <= 2100;
          current += item.repeatInterval) {
        final candidate = _lunarDateOrNull(current, month, day);
        if (candidate == null) continue;
        if (forward && !candidate.isBefore(boundary)) return candidate;
        if (!forward && candidate.isAfter(boundary)) return previous;
        previous = candidate;
      }
      return forward ? null : previous;
    }

    DateTime? previous;
    var currentYear = year;
    var months = lunar.LunarYear.fromYear(currentYear).getMonthsInYear();
    var index = months.indexWhere((value) => value.getMonth() == month);
    if (index < 0) throw const FormatException('Invalid lunar month');
    while (currentYear <= boundary.year + 2) {
      final candidate = _lunarDate(currentYear, months[index].getMonth(), day,
          clampDay: true);
      if (forward && !candidate.isBefore(boundary)) return candidate;
      if (!forward && candidate.isAfter(boundary)) return previous;
      previous = candidate;
      index += item.repeatInterval;
      while (index >= months.length) {
        index -= months.length;
        currentYear++;
        months = lunar.LunarYear.fromYear(currentYear).getMonthsInYear();
      }
    }
    return forward ? null : previous;
  }

  DateTime? _lunarDateOrNull(int year, int month, int day) {
    final value = lunar.LunarMonth.fromYm(year, month);
    if (value == null) return null;
    return _lunarDate(year, month, day, clampDay: true);
  }

  DateTime _lunarDate(int year, int month, int day, {bool clampDay = false}) {
    final value = lunar.LunarMonth.fromYm(year, month);
    if (value == null || day < 1 || (!clampDay && day > value.getDayCount())) {
      throw const FormatException('Invalid lunar date');
    }
    final solar = lunar.Lunar.fromYmd(
            year, month, day > value.getDayCount() ? value.getDayCount() : day)
        .getSolar();
    return DateTime(solar.getYear(), solar.getMonth(), solar.getDay());
  }
}
