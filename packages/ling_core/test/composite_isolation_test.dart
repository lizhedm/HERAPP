// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 断言逐例对照 tests/oracle_fixtures.json。

import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

import 'oracle.dart';

void main() {
  // SYS-RULE-002 [P0] 天气综合分与封面综合关系分对同一组分数互不影响
  // 需求 REQ-16-14 / 章节 7.1, 5.1
  // given: 总分 88、情绪分 82、亲密度 90、沟通比 85
  // when: 分别计算天气综合分与封面综合关系分
  // then: 天气综合分为 86
  // then: 封面综合关系分为 87，由 亲密度×0.6 + 情绪分×0.4 得出
  // then: 两套权重各自独立，任一权重变更不影响另一套的结果
  // then: 沟通比只进入天气综合分，不进入封面综合关系分
  // oracle: cover_score，期望值取自 tests/oracle_fixtures.json
  test('双综合分独立', () {
    checkOracle('SYS-RULE-002', (c) => CoverService.compositeScore(asInt(c.args[0])!, asInt(c.args[1])!));
    // 同一组分数分别进入两套权重。
    expect(WeatherService.compositeScore(overall: 88, emotion: 82, intimacy: 90, balance: 85), 86);
    expect(CoverService.compositeScore(90, 82), 87);
    // 沟通比只影响天气综合分。
    expect(WeatherService.compositeScore(overall: 88, emotion: 82, intimacy: 90, balance: 0),
        isNot(WeatherService.compositeScore(overall: 88, emotion: 82, intimacy: 90, balance: 100)));
  });
}
