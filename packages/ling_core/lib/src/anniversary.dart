import 'enums.dart';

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
}

class AnniversaryService {
  const AnniversaryService();

  bool occursOn(Anniversary item, DateTime date) =>
      nextOnOrAfter(item, date) == DateTime(date.year, date.month, date.day);

  DateTime? nextOnOrAfter(Anniversary item, DateTime date) {
    if (item.deleted) return null;
    final target = DateTime.parse(item.targetDate);
    final from = DateTime(date.year, date.month, date.day);
    if (!target.isBefore(from)) return target;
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
    if (item.deleted) return null;
    final target = DateTime.parse(item.targetDate);
    final through = DateTime(date.year, date.month, date.day);
    if (target.isAfter(through)) return null;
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
}
