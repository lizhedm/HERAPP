// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 断言逐例对照 tests/oracle_fixtures.json。

import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

import 'oracle.dart';

void main() {
  // SYS-RULE-010 [P0] 封面综合关系分按亲密 0.6、情绪 0.4 加权并四舍五入
  // 需求 REQ-16-33 / 章节 5.1
  // 屏幕 C1
  // given: 一组亲密度与情绪分，取值均在 0-100
  // when: 计算封面综合关系分
  // then: 结果等于 亲密度×0.6 + 情绪分×0.4 四舍五入取整
  // then: 亲密度 90、情绪分 82 得 87
  // then: 权重不含总分；封面等级只用于规则说明页与高光快照，不参与选图
  // oracle: cover_score，期望值取自 tests/oracle_fixtures.json
  test('封面综合关系分加权', () {
    checkOracle('SYS-RULE-010', (c) => CoverService.compositeScore(asInt(c.args[0])!, asInt(c.args[1])!));
  });

  // SYS-RULE-011 [P0] 封面等级 L1-L5 在每个区间端点取到唯一等级
  // 需求 REQ-16-33 / 章节 5.1
  // 屏幕 C1, H5
  // given: 0-100 的封面综合关系分
  // when: 按 5.1 的等级区间映射
  // then: L1 覆盖 0-20，L2 覆盖 21-40，L3 覆盖 41-60，L4 覆盖 61-80，L5 覆盖 81-100
  // then: 5 个区间的 10 个端点各命中唯一等级，区间无空隙、无重叠
  // oracle: cover_level，期望值取自 tests/oracle_fixtures.json
  test('封面等级端点', () {
    checkOracle('SYS-RULE-011', (c) => CoverService.levelOf(asInt(c.args[0])!, asInt(c.args[1])!).name);
  });

  // SYS-RULE-012 [P0] 亲密度档 D1-D5 与情绪档 E1-E4 在端点取到唯一档位
  // 需求 REQ-16-33 / 章节 5.1
  // 屏幕 H5
  // given: 0-100 的亲密度与 0-100 的情绪分
  // when: 按 5.1 的档位区间映射
  // then: 亲密度档按 20 分一档切为 5 档
  // then: 情绪档按 25 分一档切为 4 档
  // then: 两套档位各自独立，端点处只命中一个档位
  // oracle: intimacy_tier，期望值取自 tests/oracle_fixtures.json
  test('亲密度档端点', () {
    checkOracle('SYS-RULE-012', (c) => CoverService.intimacyTier(asInt(c.args[0])!).name);
    for (var s = 0; s <= 100; s++) {
      expect(() => CoverService.intimacyTier(s), returnsNormally, reason: '亲密度 $s');
    }
  });

  // SYS-RULE-013 [P0] 情绪档 E1-E4 在端点取到唯一档位
  // 需求 REQ-16-33 / 章节 5.1
  // 屏幕 H5
  // given: 0-100 的情绪分
  // when: 按 5.1 的情绪档区间映射
  // then: E1 覆盖 0-25，E2 覆盖 26-50，E3 覆盖 51-75，E4 覆盖 76-100
  // oracle: emotion_tier，期望值取自 tests/oracle_fixtures.json
  test('情绪档端点', () {
    checkOracle('SYS-RULE-013', (c) => CoverService.emotionTier(asInt(c.args[0])!).name);
    for (var s = 0; s <= 100; s++) {
      expect(() => CoverService.emotionTier(s), returnsNormally, reason: '情绪分 $s');
    }
  });
}
