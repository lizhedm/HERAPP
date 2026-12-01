import 'rounding.dart';
import 'thresholds.dart';

/// 双方在一个维度上的取值，[a] 为甲方，[b] 为乙方。
typedef Pair<T> = (T a, T b);

/// 沟通比的四个分项输入。需求 6.4。
class BalanceInput {
  const BalanceInput({
    required this.msgCounts,
    required this.charCounts,
    this.initiations,
    this.replyIntervals,
    this.continuations,
  });

  /// 双方消息条数。
  final Pair<int> msgCounts;

  /// 双方消息字数。
  final Pair<int> charCounts;

  /// 双方各自发起的连续对话段数。
  final Pair<int>? initiations;

  /// 双方各自的段内回复间隔（秒），间隔归属回复方。
  final Pair<List<num>>? replyIntervals;

  /// 双方各自的（被接话次数，非段末消息数）。
  final Pair<(int taken, int nonEnd)>? continuations;
}

/// 沟通比。需求 6.4：只看双方对等程度，不看消息数量。
class BalanceService {
  const BalanceService([this.thresholds = const RuleThresholds()]);

  final RuleThresholds thresholds;

  static const double effortWeight = 0.30;
  static const double initiationWeight = 0.25;
  static const double responseWeight = 0.25;
  static const double continuationWeight = 0.20;

  /// 单项对等度：2 × min ÷ (甲 + 乙) × 100。两值同时为 0 按完全对等记 100。
  static int ratio(num a, num b) {
    if (a < 0 || b < 0) throw ArgumentError('对等度输入为负: $a, $b');
    final total = a + b;
    if (total == 0) return 100;
    final low = a < b ? a : b;
    return roundHalfUp(2 * low / total * 100);
  }

  /// 中位数。空列表返回 null。需求 6.1 第 12 项与 6.4 响应对等共用。
  static double? median(List<num> values) {
    if (values.isEmpty) return null;
    final ordered = [...values]..sort();
    final mid = ordered.length ~/ 2;
    if (ordered.length.isOdd) return ordered[mid].toDouble();
    return (ordered[mid - 1] + ordered[mid]) / 2;
  }

  /// 消息总条数少于 [RuleThresholds.balanceMinMessages] 时返回 null，表示沟通比缺失。
  int? communicationBalance(BalanceInput input) {
    final (ma, mb) = input.msgCounts;
    if (ma + mb < thresholds.balanceMinMessages) return null;

    final (ca, cb) = input.charCounts;
    final effortCount = ratio(ma, mb);
    final effortChars = ratio(ca, cb);
    final items = <(double, int)>[
      (effortWeight, effortCount < effortChars ? effortCount : effortChars),
    ];

    final init = input.initiations;
    if (init != null && init.$1 + init.$2 >= 2) {
      items.add((initiationWeight, ratio(init.$1, init.$2)));
    }

    final reply = input.replyIntervals;
    if (reply != null && reply.$1.isNotEmpty && reply.$2.isNotEmpty) {
      items.add((responseWeight, ratio(median(reply.$1)!, median(reply.$2)!)));
    }

    final cont = input.continuations;
    if (cont != null && cont.$1.$2 >= 1 && cont.$2.$2 >= 1) {
      items.add((continuationWeight, ratio(cont.$1.$1 / cont.$1.$2, cont.$2.$1 / cont.$2.$2)));
    }

    var weightSum = 0.0;
    var weighted = 0.0;
    for (final (w, v) in items) {
      weightSum += w;
      weighted += w * v;
    }
    return roundHalfUp(weighted / weightSum);
  }
}
