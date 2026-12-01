import 'enums.dart';
import 'rounding.dart';

/// 一个日历日。只持有年月日，不携带时区，日期归属以日文件的 `date` 字段为准（需求 6.1）。
class CalendarDate implements Comparable<CalendarDate> {
  const CalendarDate(this.year, this.month, this.day);

  /// 解析 `YYYY-MM-DD`。格式不符抛出 [FormatException]。
  factory CalendarDate.parse(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
    if (m == null) throw FormatException('日期格式应为 YYYY-MM-DD', iso);
    return CalendarDate(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  final int year;
  final int month;
  final int day;

  DateTime get _utc => DateTime.utc(year, month, day);

  /// ISO 星期，周一为 1、周日为 7。
  int get weekday => _utc.weekday;

  CalendarDate addDays(int n) {
    final d = _utc.add(Duration(days: n));
    return CalendarDate(d.year, d.month, d.day);
  }

  static int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

  String get iso =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(CalendarDate other) => iso.compareTo(other.iso);

  @override
  bool operator ==(Object other) => other is CalendarDate && other.iso == iso;

  @override
  int get hashCode => iso.hashCode;

  @override
  String toString() => iso;
}

/// ISO 8601 周。[year] 为 ISO 年，跨年周归属按 ISO 规则。
class IsoWeek {
  const IsoWeek(this.year, this.week, this.monday);
  final int year;
  final int week;

  /// 该周周一，即周首。
  final CalendarDate monday;

  CalendarDate get sunday => monday.addDays(6);

  List<CalendarDate> get days => [for (var i = 0; i < 7; i++) monday.addDays(i)];

  String get key => '$year-W${week.toString().padLeft(2, '0')}';
}

/// 周期键与周期聚合。需求 9.2，技术方案 4.3。
class TrendService {
  const TrendService();

  static IsoWeek isoWeekOf(CalendarDate date) {
    final monday = date.addDays(1 - date.weekday);
    // ISO 年取该周周四所在的公历年。
    final thursday = monday.addDays(3);
    final jan1 = CalendarDate(thursday.year, 1, 1);
    final ordinal = thursday._utc.difference(jan1._utc).inDays;
    return IsoWeek(thursday.year, ordinal ~/ 7 + 1, monday);
  }

  /// 周 `2026-W46`、月 `2026-11`、年 `2026`。
  static String periodKey(CalendarDate date, TrendGranularity granularity) {
    switch (granularity) {
      case TrendGranularity.WEEK:
        return isoWeekOf(date).key;
      case TrendGranularity.MONTH:
        return '${date.year}-${date.month.toString().padLeft(2, '0')}';
      case TrendGranularity.YEAR:
        return '${date.year}';
    }
  }

  /// 已评估日期的算术平均并四舍五入。空则缺失。
  static int? average(List<int> values) {
    if (values.isEmpty) return null;
    return roundHalfUp(values.reduce((a, b) => a + b) / values.length);
  }

  /// 参与均分与周期天气的评估状态：评估成功与待重评（需求 4.1、6.2、9.2）。
  static bool countsTowardAverage(EvaluationStatus? status, int msgCount) =>
      msgCount > 0 && (status == EvaluationStatus.SUCCESS || status == EvaluationStatus.STALE);
}
