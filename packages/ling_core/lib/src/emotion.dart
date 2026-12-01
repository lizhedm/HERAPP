import 'cover.dart' show bandOf;
import 'enums.dart';

/// 情绪着色的明度档。需求 9.4。
enum EmotionBrightness { VIVID, MID_HIGH, MID_LOW, DIM }

/// 情绪着色结果。[family] 为 null 表示中性灰，此时 [brightness] 也为 null。
class EmotionTint {
  const EmotionTint(this.family, this.brightness);
  const EmotionTint.neutral()
      : family = null,
        brightness = null;

  final EmotionColorFamily? family;
  final EmotionBrightness? brightness;

  bool get isNeutral => family == null;

  /// 与参考实现对齐的色系键，中性灰为 `NEUTRAL_GRAY`。
  String get familyKey => family?.name ?? 'NEUTRAL_GRAY';

  @override
  bool operator ==(Object other) =>
      other is EmotionTint && other.family == family && other.brightness == brightness;

  @override
  int get hashCode => Object.hash(family, brightness);

  @override
  String toString() => 'EmotionTint($familyKey, ${brightness?.name})';
}

/// 30 种情绪到 6 色系、情绪分到 4 明度档。需求 9.3、9.4。
class EmotionService {
  const EmotionService();

  static const Map<EmotionType, EmotionColorFamily> familyOf = {
    EmotionType.HAPPY: EmotionColorFamily.WARM_YELLOW,
    EmotionType.EXCITED: EmotionColorFamily.WARM_YELLOW,
    EmotionType.PLAYFUL: EmotionColorFamily.WARM_YELLOW,
    EmotionType.PROUD: EmotionColorFamily.WARM_YELLOW,
    EmotionType.EXPECTANT: EmotionColorFamily.WARM_YELLOW,
    EmotionType.AFFECTIONATE: EmotionColorFamily.PINK,
    EmotionType.DOTING: EmotionColorFamily.PINK,
    EmotionType.TOUCHED: EmotionColorFamily.PINK,
    EmotionType.GRATEFUL: EmotionColorFamily.PINK,
    EmotionType.JEALOUS: EmotionColorFamily.PINK,
    EmotionType.CALM: EmotionColorFamily.LIGHT_GREEN,
    EmotionType.HEALED: EmotionColorFamily.LIGHT_GREEN,
    EmotionType.RELIEVED: EmotionColorFamily.LIGHT_GREEN,
    EmotionType.NEUTRAL: EmotionColorFamily.LIGHT_GREEN,
    EmotionType.DOWN: EmotionColorFamily.LIGHT_BLUE,
    EmotionType.SAD: EmotionColorFamily.LIGHT_BLUE,
    EmotionType.WRONGED: EmotionColorFamily.LIGHT_BLUE,
    EmotionType.DISAPPOINTED: EmotionColorFamily.LIGHT_BLUE,
    EmotionType.NOSTALGIC: EmotionColorFamily.LIGHT_BLUE,
    EmotionType.ANGRY: EmotionColorFamily.ORANGE_RED,
    EmotionType.IRRITABLE: EmotionColorFamily.ORANGE_RED,
    EmotionType.ANXIOUS: EmotionColorFamily.ORANGE_RED,
    EmotionType.CONFLICTED: EmotionColorFamily.ORANGE_RED,
    EmotionType.BORED: EmotionColorFamily.GRAY_BROWN,
    EmotionType.TIRED: EmotionColorFamily.GRAY_BROWN,
    EmotionType.INDIFFERENT: EmotionColorFamily.GRAY_BROWN,
    EmotionType.AWKWARD: EmotionColorFamily.GRAY_BROWN,
    EmotionType.HELPLESS: EmotionColorFamily.GRAY_BROWN,
    EmotionType.GUILTY: EmotionColorFamily.GRAY_BROWN,
    EmotionType.SURPRISED: EmotionColorFamily.GRAY_BROWN,
  };

  static const List<(int, EmotionBrightness)> brightnessBands = [
    (76, EmotionBrightness.VIVID),
    (51, EmotionBrightness.MID_HIGH),
    (26, EmotionBrightness.MID_LOW),
    (0, EmotionBrightness.DIM),
  ];

  static EmotionBrightness brightnessOf(int emotionScore) => bandOf(brightnessBands, emotionScore);

  /// 待评估、评估中、评估失败与无评估记录均为中性灰。SUCCESS 与 STALE 按类型与分数着色。
  static EmotionTint tintOf(EmotionType type, int emotionScore, [EvaluationStatus? status = EvaluationStatus.SUCCESS]) {
    if (!isColored(status)) return const EmotionTint.neutral();
    return EmotionTint(familyOf[type], brightnessOf(emotionScore));
  }

  /// 以中文情绪名着色。枚举外的取值返回 null，表示数据异常，不落入任意色系。
  static EmotionTint? tintOfLabel(String label, int emotionScore, [EvaluationStatus? status = EvaluationStatus.SUCCESS]) {
    final type = EmotionType.fromLabel(label);
    if (type == null) return null;
    return tintOf(type, emotionScore, status);
  }

  static bool isColored(EvaluationStatus? status) =>
      status == EvaluationStatus.SUCCESS || status == EvaluationStatus.STALE;
}
