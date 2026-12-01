import 'enums.dart';
import 'rounding.dart';

/// 封面综合关系分与档位。需求 5.1。
///
/// 封面图由后端分配（需求 5.2），本服务的等级与档位只用于规则说明页与高光快照，不参与选图。
class CoverService {
  const CoverService();

  // 需求 5.1 的两项权重，不含总分与沟通比，与天气综合分互相独立。
  static const double intimacyWeight = 0.6;
  static const double emotionWeight = 0.4;

  static const List<(int, CoverLevel)> levelBands = [
    (81, CoverLevel.L5),
    (61, CoverLevel.L4),
    (41, CoverLevel.L3),
    (21, CoverLevel.L2),
    (0, CoverLevel.L1),
  ];

  static const List<(int, CoverIntimacyTier)> intimacyBands = [
    (81, CoverIntimacyTier.D5),
    (61, CoverIntimacyTier.D4),
    (41, CoverIntimacyTier.D3),
    (21, CoverIntimacyTier.D2),
    (0, CoverIntimacyTier.D1),
  ];

  static const List<(int, CoverEmotionTier)> emotionBands = [
    (76, CoverEmotionTier.E4),
    (51, CoverEmotionTier.E3),
    (26, CoverEmotionTier.E2),
    (0, CoverEmotionTier.E1),
  ];

  static int compositeScore(int intimacy, int emotion) =>
      roundHalfUp(intimacy * intimacyWeight + emotion * emotionWeight);

  static CoverLevel levelOf(int intimacy, int emotion) =>
      bandOf(levelBands, compositeScore(intimacy, emotion));

  static CoverIntimacyTier intimacyTier(int intimacy) => bandOf(intimacyBands, intimacy);

  static CoverEmotionTier emotionTier(int emotion) => bandOf(emotionBands, emotion);
}

/// 0-100 分值的区间映射，[bands] 按下界降序排列。越界抛出 [RangeError]。
T bandOf<T>(List<(int, T)> bands, int value) {
  if (value < 0 || value > 100) throw RangeError.range(value, 0, 100, 'value');
  for (final (low, name) in bands) {
    if (value >= low) return name;
  }
  throw StateError('unreachable');
}
