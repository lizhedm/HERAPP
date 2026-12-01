import 'enums.dart';
import 'rounding.dart';
import 'thresholds.dart';

/// 周期天气结果。已评估日期数为 0 时 [weather] 为 PENDING、[avgScore] 为 null。
class PeriodWeather {
  const PeriodWeather(this.weather, this.avgScore);
  final WeatherType weather;
  final int? avgScore;

  @override
  bool operator ==(Object other) =>
      other is PeriodWeather && other.weather == weather && other.avgScore == avgScore;

  @override
  int get hashCode => Object.hash(weather, avgScore);

  @override
  String toString() => 'PeriodWeather($weather, $avgScore)';
}

/// 关系天气。需求 7.1-7.3。
class WeatherService {
  const WeatherService([this.thresholds = const RuleThresholds()]);

  final RuleThresholds thresholds;

  // 需求 7.1 的四项权重。与封面综合关系分的权重互相独立（需求 5.1）。
  static const double overallWeight = 0.4;
  static const double emotionWeight = 0.25;
  static const double intimacyWeight = 0.15;
  static const double balanceWeight = 0.2;

  /// 需求 7.2 第 4-12 条，自上而下首个满足 `score >= low` 的区间。
  static const List<(int, WeatherType)> bands = [
    (95, WeatherType.RAINBOW),
    (85, WeatherType.SUNNY),
    (75, WeatherType.PARTLY_CLOUDY),
    (65, WeatherType.CLOUDY),
    (55, WeatherType.WINDY),
    (45, WeatherType.LIGHT_RAIN),
    (35, WeatherType.RAIN),
    (25, WeatherType.HEAVY_RAIN),
    (0, WeatherType.THUNDERSTORM),
  ];

  /// 天气综合分。沟通比缺失时剔除该项，按剩余三项权重之和归一化。
  ///
  /// 运算顺序与参考实现一致，使浮点中间值逐位相同，0.5 边界不出现跨语言偏差。
  static int compositeScore({
    required int overall,
    required int emotion,
    required int intimacy,
    int? balance,
  }) {
    final weighted = overall * overallWeight + emotion * emotionWeight + intimacy * intimacyWeight;
    if (balance == null) return roundHalfUp(weighted / (1 - balanceWeight));
    return roundHalfUp(weighted + balance * balanceWeight);
  }

  /// 按天气综合分做区间映射。越界抛出 [RangeError]。
  static WeatherType byBand(int score) {
    if (score < 0 || score > 100) throw RangeError.range(score, 0, 100, 'score');
    for (final (low, weather) in bands) {
      if (score >= low) return weather;
    }
    throw StateError('unreachable');
  }

  /// 日天气。需求 7.2，按优先级依次判定，前一条命中即停止。
  ///
  /// [status] 为 null 表示该日期没有评估记录，按 PENDING 处理。
  /// STALE 日期由调用方传入上次成功评估的分数，从优先级 2 起参与判定。
  WeatherType dayWeather({
    required EvaluationStatus? status,
    required bool synced,
    required int msgCount,
    int? balance,
    int? overall,
    int? emotion,
    int? intimacy,
  }) {
    // 优先级 1：待评估
    if (!synced ||
        msgCount == 0 ||
        status == null ||
        status == EvaluationStatus.PENDING ||
        status == EvaluationStatus.RUNNING ||
        status == EvaluationStatus.FAILED) {
      return WeatherType.PENDING;
    }
    // 优先级 2：雾
    if (balance != null && balance < thresholds.fogBalanceBelow) return WeatherType.FOG;
    // 优先级 3：雪
    if (msgCount < thresholds.snowMessageCountBelow &&
        emotion != null &&
        emotion >= thresholds.snowEmotionAtLeast) {
      return WeatherType.SNOW;
    }
    // 优先级 4-12：综合分区间。分数不全视为评估结果残缺，按待评估展示。
    if (overall == null || emotion == null || intimacy == null) return WeatherType.PENDING;
    return byBand(compositeScore(
        overall: overall, emotion: emotion, intimacy: intimacy, balance: balance));
  }

  /// 周 / 月天气。需求 7.3：取已评估日期天气综合分的平均值映射区间，不应用雾与雪。
  static PeriodWeather periodWeather(List<int> scores) {
    if (scores.isEmpty) return const PeriodWeather(WeatherType.PENDING, null);
    final avg = roundHalfUp(scores.reduce((a, b) => a + b) / scores.length);
    return PeriodWeather(byBand(avg), avg);
  }
}
