// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 断言逐例对照 tests/oracle_fixtures.json。

import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

import 'oracle.dart';

Map<String, String?> _tint(OracleCase c) {
  final k = c.kwargs;
  final label = (k['emotion_type'] ?? c.args[0]) as String;
  final score = asInt(k['emotion_score'] ?? c.args[1])!;
  final statusName = (k['eval_status'] ?? (c.args.length > 2 ? c.args[2] : 'SUCCESS')) as String;
  final tint = EmotionService.tintOfLabel(label, score, enumByName(EvaluationStatus.values, statusName));
  return {'family': tint?.familyKey, 'brightness': tint?.brightness?.name};
}

void main() {
  // SYS-RULE-030 [P0] 30 种情绪完整映射到 6 个色系，无遗漏无重复归属
  // 需求 REQ-16-19 / 章节 9.4
  // 屏幕 E2, E3
  // given: 需求 9.4 列出的 30 种情绪类型
  // when: 查询每种情绪的色系
  // then: 30 种情绪各归属唯一色系
  // then: 暖黄、粉、浅绿、浅蓝、橙红、灰褐 6 个色系合计覆盖 30 种情绪
  // then: 枚举外的情绪类型视为数据异常，不落入任意色系
  // oracle: emotion_color，期望值取自 tests/oracle_fixtures.json
  test('情绪色系全映射', () {
    checkOracle('SYS-RULE-030', _tint);
    // 30 种情绪都有色系，6 个色系都被用到。
    expect(EmotionType.values, hasLength(30));
    for (final t in EmotionType.values) {
      expect(EmotionService.familyOf[t], isNotNull, reason: t.label);
    }
    expect(EmotionService.familyOf.values.toSet(), EmotionColorFamily.values.toSet());
    // 枚举外的类型不落入任何色系。
    expect(EmotionService.tintOfLabel('不存在的情绪', 80), isNull);
  });

  // SYS-RULE-031 [P0] 情绪分决定明度档，4 个区间在端点取到唯一明度
  // 需求 REQ-16-19 / 章节 9.4
  // 屏幕 E2, E3
  // given: 固定情绪类型与 0-100 的情绪分
  // when: 计算情绪着色的明度档
  // then: 76-100 为高饱和，51-75 为中高，26-50 为中低，0-25 为暗
  // then: 4 个区间的 8 个端点各命中唯一明度档
  // then: 色系由情绪类型决定，明度由情绪分决定，两者互不干扰
  // oracle: emotion_color，期望值取自 tests/oracle_fixtures.json
  test('情绪明度端点', () {
    checkOracle('SYS-RULE-031', _tint);
  });

  // SYS-RULE-032 [P0] 待评估日期情绪着色为中性灰且不带明度
  // 需求 REQ-16-19 / 章节 9.3, 9.4
  // 屏幕 E2
  // given: 日期评估状态为待评估、评估中或评估失败
  // when: 计算情绪着色
  // then: 色系为中性灰
  // then: 明度为空，着色不依赖情绪分
  // then: 评估成功与待重评状态按情绪类型与情绪分正常着色
  // oracle: emotion_color，期望值取自 tests/oracle_fixtures.json
  test('待评估中性灰', () {
    checkOracle('SYS-RULE-032', _tint);
    // 没有评估记录按待评估处理。
    expect(EmotionService.tintOf(EmotionType.HAPPY, 80, null).isNeutral, isTrue);
  });
}
