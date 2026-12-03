import 'balance.dart';
import 'enums.dart';

/// 统计所需的最小消息视图。[timestampSeconds] 为 UTC 秒，[senderId] 取日文件 participants 的 id。
class StatMessage {
  const StatMessage({
    required this.senderId,
    required this.timestampSeconds,
    required this.type,
    this.content = '',
    this.id = '',
  });

  final String senderId;
  final num timestampSeconds;
  final MessageType type;
  final String content;

  /// 日文件中的消息 id。同一秒内的多条消息按 id 排序，与导出端一致。
  final String id;
}

/// 按（时间，id，原始位置）升序排列。Dart 的 sort 不保证稳定，原始位置兜底保证结果确定。
List<StatMessage> _ordered(Iterable<StatMessage> messages) {
  final indexed = messages.toList().asMap().entries.toList()
    ..sort((x, y) {
      final byTime = x.value.timestampSeconds.compareTo(y.value.timestampSeconds);
      if (byTime != 0) return byTime;
      final byId = x.value.id.compareTo(y.value.id);
      return byId != 0 ? byId : x.key.compareTo(y.key);
    });
  return [for (final e in indexed) e.value];
}

/// 需求 6.1 的 12 项互动统计结果。消息条数为 0 时 [messageCount] 为 0，其余项为 null。
class DayStats {
  const DayStats({
    required this.messageCount,
    required this.charCount,
    required this.countBySide,
    required this.charsBySide,
    required this.firstMessageAt,
    required this.lastMessageAt,
    required this.segmentCount,
    required this.longestSegmentLength,
    required this.replyGapMedianSeconds,
    required this.balance,
  });

  final int messageCount;
  final int? charCount;
  final Map<String, int> countBySide;
  final Map<String, int> charsBySide;
  final num? firstMessageAt;
  final num? lastMessageAt;
  final int? segmentCount;
  final int? longestSegmentLength;
  final double? replyGapMedianSeconds;

  /// 沟通比。消息不足最小样本量时为 null（需求 6.4）。
  final int? balance;

  bool get isEmpty => messageCount == 0;
}

/// 互动统计。需求 6.1。
class StatsService {
  const StatsService([this.balanceService = const BalanceService()]);

  final BalanceService balanceService;

  /// 相邻消息间隔超过该秒数视为新段。恰为 1800 秒归入同一段。
  static const int segmentGapSeconds = 30 * 60;

  /// 字数口径：TEXT 内容中的中文汉字数量，空白、拉丁字母、数字、标点和表情不计入。
  static int textLength(String content) => content.runes.where(_isChinese).length;

  static bool _isChinese(int rune) =>
      (rune >= 0x3400 && rune <= 0x4DBF) ||
      (rune >= 0x4E00 && rune <= 0x9FFF) ||
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0x20000 && rune <= 0x2FA1F);

  /// 单条消息的字数。TEXT 以外的类型计 0。
  static int charsOf(StatMessage m) => m.type == MessageType.TEXT ? textLength(m.content) : 0;

  static int segmentCount(List<num> timestamps) => _runs(timestamps).length;

  static int longestSegment(List<num> timestamps) {
    final runs = _runs(timestamps);
    return runs.isEmpty ? 0 : runs.reduce((a, b) => a > b ? a : b);
  }

  /// 排序后按间隔切段，返回每段条数。乱序输入先排序，结果与有序输入一致。
  static List<int> _runs(List<num> timestamps) {
    if (timestamps.isEmpty) return const [];
    final ordered = [...timestamps]..sort();
    final runs = <int>[1];
    for (var i = 1; i < ordered.length; i++) {
      if (ordered[i] - ordered[i - 1] > segmentGapSeconds) {
        runs.add(1);
      } else {
        runs[runs.length - 1]++;
      }
    }
    return runs;
  }

  /// 按段切分消息。入参须已排除系统消息并按时间升序。
  static List<List<StatMessage>> splitSegments(List<StatMessage> ordered) {
    final segments = <List<StatMessage>>[];
    for (final m in ordered) {
      if (segments.isEmpty ||
          m.timestampSeconds - segments.last.last.timestampSeconds > segmentGapSeconds) {
        segments.add([m]);
      } else {
        segments.last.add(m);
      }
    }
    return segments;
  }

  /// 计算一天的互动统计与沟通比。[sides] 为双方 id，顺序即沟通比的甲乙。
  ///
  /// 系统消息不计入任何统计项，也不参与连续对话段判定。
  DayStats compute(List<StatMessage> messages, {required (String, String) sides}) {
    final (a, b) = sides;
    final active = _ordered(messages.where((m) => m.type != MessageType.SYSTEM));

    if (active.isEmpty) {
      return DayStats(
        messageCount: 0,
        charCount: null,
        countBySide: {a: 0, b: 0},
        charsBySide: {a: 0, b: 0},
        firstMessageAt: null,
        lastMessageAt: null,
        segmentCount: null,
        longestSegmentLength: null,
        replyGapMedianSeconds: null,
        balance: null,
      );
    }

    final countBySide = {a: 0, b: 0};
    final charsBySide = {a: 0, b: 0};
    var chars = 0;
    for (final m in active) {
      final c = charsOf(m);
      chars += c;
      if (countBySide.containsKey(m.senderId)) {
        countBySide[m.senderId] = countBySide[m.senderId]! + 1;
        charsBySide[m.senderId] = charsBySide[m.senderId]! + c;
      }
    }

    final segments = splitSegments(active);
    final initiations = {a: 0, b: 0};
    final gaps = <String, List<num>>{a: [], b: []};
    final nonEnd = {a: 0, b: 0};
    final taken = {a: 0, b: 0};
    for (final seg in segments) {
      final starter = seg.first.senderId;
      if (initiations.containsKey(starter)) initiations[starter] = initiations[starter]! + 1;
      for (var i = 1; i < seg.length; i++) {
        final prev = seg[i - 1];
        final cur = seg[i];
        if (nonEnd.containsKey(prev.senderId)) {
          nonEnd[prev.senderId] = nonEnd[prev.senderId]! + 1;
          if (cur.senderId != prev.senderId) taken[prev.senderId] = taken[prev.senderId]! + 1;
        }
        if (cur.senderId != prev.senderId && gaps.containsKey(cur.senderId)) {
          gaps[cur.senderId]!.add(cur.timestampSeconds - prev.timestampSeconds);
        }
      }
    }

    final balance = balanceService.communicationBalance(BalanceInput(
      msgCounts: (countBySide[a]!, countBySide[b]!),
      charCounts: (charsBySide[a]!, charsBySide[b]!),
      initiations: segments.length >= 2 ? (initiations[a]!, initiations[b]!) : null,
      replyIntervals: (gaps[a]!, gaps[b]!),
      continuations: ((taken[a]!, nonEnd[a]!), (taken[b]!, nonEnd[b]!)),
    ));

    return DayStats(
      messageCount: active.length,
      charCount: chars,
      countBySide: countBySide,
      charsBySide: charsBySide,
      firstMessageAt: active.first.timestampSeconds,
      lastMessageAt: active.last.timestampSeconds,
      segmentCount: segments.length,
      longestSegmentLength: segments.map((s) => s.length).reduce((x, y) => x > y ? x : y),
      replyGapMedianSeconds: BalanceService.median([...gaps[a]!, ...gaps[b]!]),
      balance: balance,
    );
  }
}
