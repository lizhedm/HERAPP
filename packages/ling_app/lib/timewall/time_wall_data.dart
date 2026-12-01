import 'package:ling_core/ling_core.dart';

/// 一天在时间墙上的展示数据。聚合口径见需求 4.1、4.3、7.3：
/// 只有评估状态为 SUCCESS 与 STALE 的日期计入均分与周期天气。
class DayRecord {
  const DayRecord({
    required this.date,
    required this.synced,
    required this.messageCount,
    this.fileHash,
    this.status,
    this.overallScore,
    this.emotionScore,
    this.intimacyScore,
    this.balance,
    this.emotionType,
    this.aiSummary,
    this.userSummary,
    this.highlight = false,
    this.favorite = false,
    this.hasNote = false,
    this.coverBytes,
    this.hidden = false,
    this.note,
    this.highlights = const [],
    this.funMoments = const [],
    this.observations = const {},
    this.autoHighlight = false,
    this.interaction = const {},
  });

  /// 日期，格式 yyyy-MM-dd，与日文件的 date 字段一致。
  final String date;

  /// 本地已有该日的日文件。未同步的日期仍出现在月视图里，呈现为占位态。
  final bool synced;

  /// 日文件内的消息条数。已同步但为 0 时走弱化样式。
  final int messageCount;
  final String? fileHash;

  /// 评估状态。null 表示没有评估记录。
  final EvaluationStatus? status;

  final int? overallScore;
  final int? emotionScore;
  final int? intimacyScore;
  final int? balance;
  final EmotionType? emotionType;

  /// AI 原始总结与用户总结分字段保存，展示时用户总结优先（需求 6.2）。
  final String? aiSummary;
  final String? userSummary;

  final bool highlight;
  final bool favorite;
  final bool hasNote;

  /// 已缓存的封面图字节。null 表示尚未下载，封面位展示主题占位块。
  final List<int>? coverBytes;

  /// 聊天记录按 12.4 设为不可见。总结态正文改为「内容已隐藏」。
  final bool hidden;

  /// 用户备注。非空时卡片角标显示备注图标（需求 4.9）。
  final String? note;

  /// 评估返回的亮点与有趣内容，只读展示（需求 4.10）。
  final List<String> highlights;
  final List<String> funMoments;
  final Map<String, List<String>> observations;

  /// 评估结果本身达到高光阈值。手动标记的高光为 false，用于回写时区分来源。
  final bool autoHighlight;
  final Map<String, int> interaction;

  DayRecord copyWith({
    String? userSummary,
    bool clearUserSummary = false,
    bool? favorite,
    String? note,
    bool clearNote = false,
    bool? highlight,
    bool? hidden,
  }) {
    return DayRecord(
      date: date,
      synced: synced,
      messageCount: messageCount,
      fileHash: fileHash,
      status: status,
      overallScore: overallScore,
      emotionScore: emotionScore,
      intimacyScore: intimacyScore,
      balance: balance,
      emotionType: emotionType,
      aiSummary: aiSummary,
      userSummary: clearUserSummary ? null : (userSummary ?? this.userSummary),
      highlight: highlight ?? this.highlight,
      favorite: favorite ?? this.favorite,
      hasNote: clearNote
          ? false
          : (note ?? this.note)?.trim().isNotEmpty ?? hasNote,
      coverBytes: coverBytes,
      hidden: hidden ?? this.hidden,
      note: clearNote ? null : (note ?? this.note),
      highlights: highlights,
      funMoments: funMoments,
      observations: observations,
      autoHighlight: autoHighlight,
      interaction: interaction,
    );
  }

  int get year => int.parse(date.substring(0, 4));
  int get month => int.parse(date.substring(5, 7));
  int get day => int.parse(date.substring(8, 10));

  /// 计入年/月均分、周期天气与趋势的日期：评估成功与待重评。
  bool get countsInAggregate =>
      status == EvaluationStatus.SUCCESS || status == EvaluationStatus.STALE;

  bool get evaluated => countsInAggregate;

  /// 已同步但没有消息。用户写入总结或备注后不再属于弱化样式（需求 4.4）。
  bool get isQuiet =>
      synced && messageCount == 0 && userSummary == null && !hasNote;

  /// 展示用总结。用户总结优先；两者都空时为 null，由卡片按评估状态取空文案。
  String? get displaySummary {
    final user = userSummary?.trim();
    if (user != null && user.isNotEmpty) return user;
    final ai = aiSummary?.trim();
    if (ai != null && ai.isNotEmpty) return ai;
    return null;
  }

  bool get summaryEdited =>
      userSummary != null && userSummary!.trim().isNotEmpty;

  WeatherType weather(WeatherService service) => service.dayWeather(
    status: status,
    synced: synced,
    msgCount: messageCount,
    balance: balance,
    overall: overallScore,
    emotion: emotionScore,
    intimacy: intimacyScore,
  );

  /// 天气综合分。分数不全时为 null，封面态的天气分数显示「--」。
  int? weatherScore() {
    if (!countsInAggregate) return null;
    if (overallScore == null || emotionScore == null || intimacyScore == null)
      return null;
    return WeatherService.compositeScore(
      overall: overallScore!,
      emotion: emotionScore!,
      intimacy: intimacyScore!,
      balance: balance,
    );
  }
}

/// 一个聚合区间的均分与关系天气。已评估日期数为 0 时均分为 null，天气为待评估。
class PeriodSummary {
  const PeriodSummary({
    required this.recordedDays,
    required this.evaluatedDays,
    required this.averageOverall,
    required this.averageIntimacy,
    required this.weather,
    required this.weatherScore,
  });

  final int recordedDays;
  final int evaluatedDays;
  final int? averageOverall;
  final int? averageIntimacy;
  final WeatherType weather;
  final int? weatherScore;

  static const empty = PeriodSummary(
    recordedDays: 0,
    evaluatedDays: 0,
    averageOverall: null,
    averageIntimacy: null,
    weather: WeatherType.PENDING,
    weatherScore: null,
  );
}

/// 年份卡片的 5 项摘要。年视图不展示年度关系天气（需求 4.1）。
class YearSummary {
  const YearSummary({
    required this.year,
    required this.monthsWithRecords,
    required this.totalDays,
    required this.averageOverall,
    required this.averageIntimacy,
    this.daysByMonth = const {},
  });

  final int year;
  final int monthsWithRecords;
  final int totalDays;
  final int? averageOverall;
  final int? averageIntimacy;

  /// 1 到 12 月各自的记录天数，年卡片用 12 根迷你条展示年度完整度。
  final Map<int, int> daysByMonth;
}

/// 月份宫格的一格。无记录的月份为禁用态；有记录但未评估的月份保持可点击。
class MonthCell {
  const MonthCell({
    required this.year,
    required this.month,
    required this.recordedDays,
    required this.evaluatedDays,
    required this.averageOverall,
    required this.weather,
  });

  final int year;
  final int month;
  final int recordedDays;
  final int evaluatedDays;
  final int? averageOverall;
  final WeatherType weather;

  bool get hasRecords => recordedDays > 0;
}

/// 时间墙的聚合。输入是本地已有的日期记录，输出年、月、日三级视图所需的摘要。
class TimeWallAggregator {
  const TimeWallAggregator([this.weather = const WeatherService()]);

  final WeatherService weather;

  PeriodSummary summarize(Iterable<DayRecord> days) {
    final list = days.toList();
    final evaluated = list.where((d) => d.countsInAggregate).toList();
    final scores = [
      for (final d in evaluated)
        if (d.weatherScore() != null) d.weatherScore()!,
    ];
    final period = WeatherService.periodWeather(scores);
    return PeriodSummary(
      recordedDays: list.length,
      evaluatedDays: evaluated.length,
      averageOverall: _average(evaluated.map((d) => d.overallScore)),
      averageIntimacy: _average(evaluated.map((d) => d.intimacyScore)),
      weather: period.weather,
      weatherScore: period.avgScore,
    );
  }

  /// 年视图按年份倒序。没有任何记录时返回空列表，由页面展示空状态。
  List<YearSummary> years(Iterable<DayRecord> days) {
    final byYear = <int, List<DayRecord>>{};
    for (final day in days) {
      byYear.putIfAbsent(day.year, () => []).add(day);
    }
    final result = [
      for (final entry in byYear.entries) _year(entry.key, entry.value),
    ]..sort((a, b) => b.year.compareTo(a.year));
    return result;
  }

  YearSummary _year(int year, List<DayRecord> days) {
    final summary = summarize(days);
    final months = days.map((d) => d.month).toSet();
    final byMonth = <int, int>{};
    for (final day in days) {
      byMonth[day.month] = (byMonth[day.month] ?? 0) + 1;
    }
    return YearSummary(
      year: year,
      monthsWithRecords: months.length,
      totalDays: days.length,
      averageOverall: summary.averageOverall,
      averageIntimacy: summary.averageIntimacy,
      daysByMonth: byMonth,
    );
  }

  /// 年内 12 格，1 月到 12 月。没有记录的月份格 [MonthCell.recordedDays] 为 0。
  List<MonthCell> monthsOf(int year, Iterable<DayRecord> days) {
    final ofYear = days.where((d) => d.year == year);
    final byMonth = <int, List<DayRecord>>{};
    for (final day in ofYear) {
      byMonth.putIfAbsent(day.month, () => []).add(day);
    }
    return [
      for (var month = 1; month <= 12; month++)
        _month(year, month, byMonth[month] ?? const []),
    ];
  }

  MonthCell _month(int year, int month, List<DayRecord> days) {
    final summary = summarize(days);
    return MonthCell(
      year: year,
      month: month,
      recordedDays: summary.recordedDays,
      evaluatedDays: summary.evaluatedDays,
      averageOverall: summary.averageOverall,
      weather: summary.weather,
    );
  }

  /// 月视图的日期。未出现在 [days] 里的日期不补位：
  /// 月视图只展示本地已知的日期，包含已同步与标记为未同步的日期。
  List<DayRecord> daysOf(int year, int month, Iterable<DayRecord> days) {
    final result =
        days.where((d) => d.year == year && d.month == month).toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    return result;
  }

  static int? _average(Iterable<int?> values) {
    final present = [for (final v in values) ?v];
    if (present.isEmpty) return null;
    return roundHalfUp(present.reduce((a, b) => a + b) / present.length);
  }
}

/// 均分的展示文案。已评估日期数为 0 时为「--」（需求 4.1、4.3、4.4）。
String scoreText(int? score) => score == null ? '--' : '$score';
