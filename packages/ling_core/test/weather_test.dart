// 本文件由 tests/generate.py 从 tests/registry/ 生成，测试名与用例 ID 一一对应。
// 用例的 given / when / then 见注释，断言在此实现。
// 断言逐例对照 tests/oracle_fixtures.json。

import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

import 'oracle.dart';

const _weather = WeatherService();

String _dayWeather(OracleCase c) {
  final k = c.kwargs;
  return _weather
      .dayWeather(
        status: enumByName(EvaluationStatus.values, k['eval_status'] as String?),
        synced: k['synced'] as bool,
        msgCount: asInt(k['msg_count'])!,
        balance: asInt(k['balance']),
        overall: asInt(k['overall']),
        emotion: asInt(k['emotion']),
        intimacy: asInt(k['intimacy']),
      )
      .name;
}

void main() {
  // SYS-RULE-001 [P0] 天气综合分按总分 0.4、情绪 0.25、沟通比 0.2、亲密 0.15 加权并四舍五入
  // 需求 REQ-16-14 / 章节 7.1
  // given: 一组总分、情绪分、亲密度、沟通比，取值均在 0-100
  // when: 计算天气综合分
  // then: 结果等于 总分×0.4 + 情绪分×0.25 + 亲密度×0.15 + 沟通比×0.2 四舍五入取整
  // then: 需求 7.1 的示例 88 / 82 / 90 / 85 得 86
  // then: 四项均为 0 得 0，四项均为 100 得 100
  // then: 沟通比缺失时剔除该项并按剩余权重 0.8 归一化，88 / 82 / 90 得 87
  // oracle: weather_score，期望值取自 tests/oracle_fixtures.json
  test('天气综合分加权', () {
    checkOracle('SYS-RULE-001', (c) => WeatherService.compositeScore(
          overall: asInt(c.kwargs['overall'])!,
          emotion: asInt(c.kwargs['emotion'])!,
          intimacy: asInt(c.kwargs['intimacy'])!,
          balance: asInt(c.kwargs['balance']),
        ));
  });

  // SYS-RULE-003 [P0] 天气综合分区间映射在每个区间端点取到唯一天气
  // 需求 REQ-16-15 / 章节 7.2
  // given: 0-100 的天气综合分
  // when: 按需求 7.2 第 4-12 条做字典映射
  // then: 9 个区间的 18 个端点各命中唯一天气
  // then: 0-100 区间无空隙、无重叠，任一分数不产生两个天气
  // oracle: weather_by_band，期望值取自 tests/oracle_fixtures.json
  test('天气区间端点', () {
    checkOracle('SYS-RULE-003', (c) => WeatherService.byBand(asInt(c.args[0])!).name);
    // 0-100 每个整数都落入且只落入一个区间，越界抛错。
    for (var s = 0; s <= 100; s++) {
      expect(() => WeatherService.byBand(s), returnsNormally, reason: '分数 $s');
    }
    expect(() => WeatherService.byBand(-1), throwsRangeError);
    expect(() => WeatherService.byBand(101), throwsRangeError);
  });

  // SYS-RULE-004 [P0] 日天气优先级 1 待评估覆盖未同步、零消息与未完成评估三种情形
  // 需求 REQ-16-15 / 章节 7.2
  // 屏幕 C3, C4, D7a, D7b, D8
  // given: 日期处于未同步、消息条数为 0 或评估状态为 PENDING / RUNNING / FAILED
  // when: 判定日天气
  // then: 结果为 PENDING
  // then: 命中后不进入后续优先级判定
  // oracle: day_weather，期望值取自 tests/oracle_fixtures.json
  test('待评估优先级', () {
    checkOracle('SYS-RULE-004', _dayWeather);
  });

  // SYS-RULE-005 [P0] 沟通比低于 40 时日天气为雾并遮蔽综合分区间
  // 需求 REQ-16-13, REQ-16-15 / 章节 7.2, 6.4
  // 屏幕 D6
  // given: 评估成功、消息充足、沟通比为 39
  // when: 判定日天气
  // then: 结果为 FOG
  // then: 综合分落在彩虹区间时仍返回 FOG
  // then: 沟通比为 40 时不再命中雾，按综合分 88 落入晴区间返回 SUNNY
  // then: 沟通比缺失时不命中雾，综合分按剩余权重归一化后映射
  // oracle: day_weather，期望值取自 tests/oracle_fixtures.json
  test('雾优先级', () {
    checkOracle('SYS-RULE-005', _dayWeather);
  });

  // SYS-RULE-006 [P0] 消息少于 10 条且情绪分不低于 50 时日天气为雪并遮蔽综合分区间
  // 需求 REQ-16-15 / 章节 7.2
  // given: 评估成功、沟通比不低于 40、消息 9 条、情绪分 50
  // when: 判定日天气
  // then: 结果为 SNOW
  // then: 消息 10 条时不命中雪，改按综合分区间判定，综合分 85 得 SUNNY
  // then: 情绪分 49 时不命中雪，改按综合分区间判定
  // then: 沟通比低于 40 时雾优先于雪
  // oracle: day_weather，期望值取自 tests/oracle_fixtures.json
  test('雪优先级', () {
    checkOracle('SYS-RULE-006', _dayWeather);
  });

  // SYS-RULE-007 [P0] 周期天气取该周期天气综合分平均值并跳过雾与雪规则
  // 需求 REQ-16-16 / 章节 7.3
  // 屏幕 B1, B2, B3, E1
  // given: 一个周期内若干已评估日期的天气综合分
  // when: 计算周期天气
  // then: 平均值四舍五入后按第 4-12 条区间映射
  // then: 已评估日期数为 0 时天气为 PENDING 且均分为空
  // then: 周期天气不出现 FOG 与 SNOW
  // oracle: period_weather，期望值取自 tests/oracle_fixtures.json
  test('周期天气', () {
    checkOracle('SYS-RULE-007', (c) {
      final p = WeatherService.periodWeather(asInts(c.args[0]));
      return {'weather': p.weather.name, 'avgScore': p.avgScore};
    });
    for (var s = 0; s <= 100; s++) {
      final w = WeatherService.periodWeather([s]).weather;
      expect(w, isNot(anyOf(WeatherType.FOG, WeatherType.SNOW)), reason: '均分 $s');
    }
  });

  // SYS-RULE-008 [P1] STALE 日期沿用上次成功评估的分数参与天气判定
  // 需求 REQ-16-15 / 章节 7.2, 14.19
  // 屏幕 D5
  // given: 日期评估状态为 STALE，上次成功评估的分数为 88 / 82 / 90、沟通比 85、消息 50 条
  // when: 判定日天气
  // then: 结果为 SUNNY，与该组分数在 SUCCESS 状态下的结果一致
  // then: STALE 不落入优先级 1 的待评估分支
  // oracle: day_weather，期望值取自 tests/oracle_fixtures.json
  test('STALE 沿用上次结果', () {
    checkOracle('SYS-RULE-008', _dayWeather);
  });
}
