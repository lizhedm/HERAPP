import 'enums.dart';
import 'thresholds.dart';

/// 高光触发与类型判定。需求 8.1。
class HighlightService {
  const HighlightService([this.thresholds = const RuleThresholds()]);

  final RuleThresholds thresholds;

  // 需求 8.1 类型优先级 1-3 的门槛。触发条件的门槛来自 [RuleThresholds]。
  static const int overallTypeOverallAtLeast = 90;
  static const int overallTypeEmotionAtLeast = 85;
  static const int overallTypeIntimacyAtLeast = 85;
  static const int highIntimacyAtLeast = 90;
  static const int highEmotionAtLeast = 90;

  bool triggered(int overall, int emotion) =>
      (overall >= thresholds.highlightOverallAtLeast &&
          emotion >= thresholds.highlightEmotionAtLeast) ||
      overall >= thresholds.highlightOverallAlone;

  /// 5 条优先级，前一条命中即停止。未触发返回 null。
  HighlightType? typeOf(int overall, int emotion, int intimacy, int funCount) {
    if (!triggered(overall, emotion)) return null;
    if (overall >= overallTypeOverallAtLeast &&
        emotion >= overallTypeEmotionAtLeast &&
        intimacy >= overallTypeIntimacyAtLeast) {
      return HighlightType.OVERALL;
    }
    if (intimacy >= highIntimacyAtLeast) return HighlightType.HIGH_INTIMACY;
    if (emotion >= highEmotionAtLeast) return HighlightType.HIGH_EMOTION;
    if (funCount >= thresholds.funMomentCountAtLeast) return HighlightType.FUN;
    return HighlightType.HIGH_SCORE;
  }
}
