/// 规则阈值。默认值取自 docs/config-reference.md 的 thresholds 分组，
/// 客户端从 AppConfig.thresholds 构造本结构后传入各规则函数，服务内部不再出现硬编码阈值。
class RuleThresholds {
  const RuleThresholds({
    this.fogBalanceBelow = 40,
    this.balanceMinMessages = 4,
    this.snowMessageCountBelow = 10,
    this.snowEmotionAtLeast = 50,
    this.highlightOverallAtLeast = 85,
    this.highlightEmotionAtLeast = 70,
    this.highlightOverallAlone = 90,
    this.funMomentCountAtLeast = 2,
  });

  /// 需求 7.2 优先级 2：沟通比低于该值为雾。
  final int fogBalanceBelow;

  /// 需求 6.4：消息总条数低于该值时沟通比缺失。
  final int balanceMinMessages;

  /// 需求 7.2 优先级 3：消息条数低于该值且情绪分不低于 [snowEmotionAtLeast] 为雪。
  final int snowMessageCountBelow;
  final int snowEmotionAtLeast;

  /// 需求 8.1：高光触发条件。
  final int highlightOverallAtLeast;
  final int highlightEmotionAtLeast;
  final int highlightOverallAlone;

  /// 需求 8.1：有趣对话高光所需的有趣内容条数。
  final int funMomentCountAtLeast;
}
